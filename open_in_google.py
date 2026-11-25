#!/usr/bin/env python3
"""Open local .csv / .docx (and .xlsx / .doc) files in Google Sheets / Docs.

Uploads each file to Google Drive (folder "Opened from Mac"), converts it to
the native Google format and opens it in the default browser.
Lives in ~/Code/open-in-google. Needs credentials.json from Google Cloud.
"""
import datetime
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CREDENTIALS = os.path.join(HERE, "credentials.json")
TOKEN = os.path.join(HERE, "token.json")
FOLDER_CACHE = os.path.join(HERE, "folder_id.txt")
FOLDER_NAME = "Opened from Mac"
# drive.file: the app can only see files it created itself. Nothing else in your Drive.
SCOPES = ["https://www.googleapis.com/auth/drive.file"]

SHEET = "application/vnd.google-apps.spreadsheet"
DOC = "application/vnd.google-apps.document"
TYPES = {
    ".csv": ("text/csv", SHEET),
    ".xlsx": ("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", SHEET),
    ".xls": ("application/vnd.ms-excel", SHEET),
    ".docx": ("application/vnd.openxmlformats-officedocument.wordprocessingml.document", DOC),
    ".doc": ("application/msword", DOC),
}


def log(msg):
    print(f"{datetime.datetime.now():%Y-%m-%d %H:%M:%S} {msg}", flush=True)


def _as(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')


def notify(title, msg):
    subprocess.run(["osascript", "-e",
                    f'display notification "{_as(msg)}" with title "{_as(title)}"'])


def alert(msg):
    subprocess.run(["osascript", "-e",
                    f'display dialog "{_as(msg)}" with title "Open in Google" '
                    'buttons {"OK"} default button "OK" with icon caution'])


def get_creds():
    from google.auth.exceptions import RefreshError
    from google.auth.transport.requests import Request
    from google.oauth2.credentials import Credentials
    from google_auth_oauthlib.flow import InstalledAppFlow

    creds = None
    if os.path.exists(TOKEN):
        creds = Credentials.from_authorized_user_file(TOKEN, SCOPES)
    if creds and creds.valid:
        return creds
    if creds and creds.expired and creds.refresh_token:
        try:
            creds.refresh(Request())
        except RefreshError:
            log("Refresh token rejected, signing in again")
            creds = None
    if not creds or not creds.valid:
        flow = InstalledAppFlow.from_client_secrets_file(CREDENTIALS, SCOPES)
        creds = flow.run_local_server(port=0, open_browser=True,
                                      authorization_prompt_message="",
                                      success_message="Signed in. You can close this tab.")
    with open(TOKEN, "w") as fh:
        fh.write(creds.to_json())
    os.chmod(TOKEN, 0o600)
    return creds


def get_folder(service):
    if os.path.exists(FOLDER_CACHE):
        fid = open(FOLDER_CACHE).read().strip()
        try:
            f = service.files().get(fileId=fid, fields="id,trashed").execute()
            if not f.get("trashed"):
                return fid
        except Exception:
            pass
    q = (f"name = '{FOLDER_NAME}' and mimeType = 'application/vnd.google-apps.folder' "
         "and trashed = false")
    found = service.files().list(q=q, fields="files(id)", pageSize=1).execute().get("files", [])
    if found:
        fid = found[0]["id"]
    else:
        fid = service.files().create(
            body={"name": FOLDER_NAME, "mimeType": "application/vnd.google-apps.folder"},
            fields="id").execute()["id"]
    with open(FOLDER_CACHE, "w") as fh:
        fh.write(fid)
    return fid


def upload(service, folder, path):
    from googleapiclient.http import MediaFileUpload

    ext = os.path.splitext(path)[1].lower()
    src_mime, target_mime = TYPES[ext]
    name = os.path.splitext(os.path.basename(path))[0]
    media = MediaFileUpload(path, mimetype=src_mime, resumable=True)
    f = service.files().create(
        body={"name": name, "mimeType": target_mime, "parents": [folder]},
        media_body=media, fields="id,webViewLink").execute()
    return f["webViewLink"]


def main(paths):
    log(f"Called with: {paths}")
    if not paths:
        alert("Double-click a .csv or .docx file to open it in Google Sheets or Docs.")
        return 0
    if not os.path.exists(CREDENTIALS):
        alert("Setup not finished: credentials.json is missing in " + HERE +
              ". Follow step 2 of the setup instructions.")
        return 1
    try:
        from googleapiclient.discovery import build
        service = build("drive", "v3", credentials=get_creds(), cache_discovery=False)
        folder = get_folder(service)
    except Exception as e:
        log(f"ERROR during sign-in: {e!r}")
        alert(f"Could not connect to Google Drive: {e}")
        return 1

    rc = 0
    for p in paths:
        ext = os.path.splitext(p)[1].lower()
        if ext not in TYPES:
            log(f"Skipped unsupported file: {p}")
            notify("Open in Google", f"Not supported: {os.path.basename(p)}")
            continue
        try:
            notify("Open in Google", f"Uploading {os.path.basename(p)}...")
            link = upload(service, folder, p)
            log(f"OK {p} -> {link}")
            subprocess.run(["open", link])
        except Exception as e:
            rc = 1
            log(f"ERROR {p}: {e!r}")
            alert(f"Could not open {os.path.basename(p)} in Google: {e}")
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
