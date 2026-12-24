# Upload steps on the Mac

## Vyuhbhed 0.3.0
1. In the Vyuhbhed folder: `git fetch && git checkout claude/store-ready`
2. `./tool/build-store-apk.sh` puts the signed APK in `Desktop/PhonePe-APKs`.
3. Install it on a phone and run the test table below.
4. Merge pull request 1. This publishes the new privacy policy, so do it before submitting.
5. Submit with `store/LISTING.md` and `store/screenshots/`.

| Test | Expected |
|---|---|
| Fresh install, first launch in Hindi, then again in English | Reaches Today with no download step and no permission prompt |
| Aeroplane mode: one mock interview, one resume check | Feedback matches what you typed |
| Coach: tap all six prompts | A proper answer each time |
| Settings, Helplines, tap Tele-MANAS | Dialler opens with 14416; no call is placed |
| Settings, turn on the lock, leave the app and return | Fingerprint or PIN prompt appears |
| Paste a Gemini key and ask a question | A Gemini answer; the badge says Gemini |
| Log an application, close the app fully, reopen | The application is still there |

Use one Android 10 to 12 phone and one Android 14 or newer phone.

## PahadiGear 2.5
1. In the PahadiGear folder: `git fetch && git checkout claude/store-ready`
2. Create the private key once. The command is at the top of `tool/build-store-apk.sh`. Back up the file and password.
3. `./tool/build-store-apk.sh ~/.pahadigear/store.jks 100`
4. Uninstall the old test version from the phone first; the new key cannot update it.
5. Test on a phone: drive offline for 10 minutes, change place, then open a room with a second phone and try voice, mute and block.
6. Submit with `store/LISTING.md` and `store/screenshots/`.
