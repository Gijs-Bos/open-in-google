# Open in Google

Double-click a `.csv` or `.docx` file on your Mac and it opens in **Google Sheets** or **Google Docs**.

![Illustration: double-clicking customers.csv in Finder opens it as a Google Sheet in the browser](docs/demo.png)

macOS can only set an installed app as the default for a file type, and Google Sheets and Docs live in the browser. This small helper app fills that gap: it uploads the file to your Google Drive, converts it to a Google Sheet or Doc, and opens it in your browser.

- `.csv`, `.xlsx`, `.xls` open in Google Sheets
- `.docx`, `.doc` open in Google Docs
- Converted files go into a Drive folder called **Opened from Mac**
- It only asks for the `drive.file` permission, so it can see the files it created itself and nothing else in your Drive

The installer makes it the default for `.csv` and `.docx`. For `.xlsx` and `.doc`, use right-click, **Open With, Open in Google**, or set it as the default yourself (see below).

## Good to know

- Every double-click uploads a **new copy**. Edits in Google do not flow back to the file on your Mac.
- You need your own (free) Google Cloud OAuth client. Google requires one for any app that uploads to Drive. Setup takes about 5 minutes, once.
- macOS only. Tested on Apple Silicon.

## Install

```bash
git clone https://github.com/gijs-bos/open-in-google.git "$HOME/open-in-google"
bash "$HOME/open-in-google/install.sh"
```

Or without git:

```bash
curl -fsSL https://raw.githubusercontent.com/gijs-bos/open-in-google/main/install.sh | bash
```

Both ways install into `$HOME/open-in-google`. The installer:

1. Creates a Python virtual environment with the Google client libraries
2. Builds `$HOME/Applications/Open in Google.app`
3. Makes it the default app for `.csv` and `.docx`

## Google Cloud setup (once)

1. **Create a project:** https://console.cloud.google.com/projectcreate (any name, for example "Open in Google").
2. **Enable the Drive API:** https://console.cloud.google.com/apis/library/drive.googleapis.com and click **Enable**.
3. **Set up the consent screen:** https://console.cloud.google.com/auth/overview, then **Get started**. Enter an app name and your email, choose **External**, and accept the policy.
4. **Add yourself as a test user:** https://console.cloud.google.com/auth/audience, then **Add users**. Enter the Google account you will sign in with and click **Save**. Check that it now shows in the Test users list. If you skip this, sign-in fails with *Error 403: access_denied*.
5. **Create the client:** https://console.cloud.google.com/auth/clients/create, choose **Desktop app**, then **Create**, then **Download JSON**. Google only shows this file once.
6. **Put it in place** (adjust the second path if you installed elsewhere):

```bash
mv "$HOME/Downloads/"client_secret_*.json "$HOME/open-in-google/credentials.json"
```

Now double-click a `.csv` or `.docx`. The first time, Google asks you to sign in and warns that the app is not verified. That is expected for your own app: click **Continue**.

**Why do I have to sign in again every week?** The app stays in Google's "Testing" mode, and Google expires sign-ins for testing apps after 7 days. The helper notices and opens the sign-in page for you. Publishing the app removes this, but Google then asks for a homepage and privacy policy URL.

## Set it as default for other types

Right-click a file of that type, choose **Get Info**, under **Open with** pick **Open in Google**, then click **Change All**.

## Troubleshooting

Everything is logged to `log.txt` in the install folder:

```bash
open "$HOME/open-in-google/log.txt"
```

| Problem | Fix |
|---|---|
| "Setup not finished: credentials.json is missing" | Do step 6 of the Google Cloud setup |
| Error 403: access_denied when signing in | Add your account as a test user (step 4) |
| Sign-in keeps failing after you changed accounts | Delete `token.json` in the install folder and try again |
| Double-click still opens Numbers or Excel | Run the installer again, or use Get Info, Change All |

## Uninstall

```bash
bash "$HOME/open-in-google/uninstall.sh"
```

Then delete the install folder if you no longer need it. Files already uploaded stay in your Drive.

## Licence

[Apache License 2.0](LICENSE)

Built by Gijs Bos, [Compound GTM](https://compoundgtm.io/?utm_source=github&utm_medium=referral&utm_content=open-in-google). Also by me: [Hermit CRM](https://hermitcrm.io/?utm_source=open-in-google&utm_medium=referral), a free, local CRM for one person.
