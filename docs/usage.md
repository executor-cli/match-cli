# match — usage

`match` installs signing assets (certificates and provisioning profiles) on a macOS machine, manages
keychains, and encrypts/decrypts signing files. It is a read-only consumer of signing assets: it never
creates or renews certificates or profiles (see [fastlane-match-comparison.md](fastlane-match-comparison.md)).

## Command tree

```
match install  remote-storage      <bundle-id> [options]   # certs + profiles from S3
match install  apple-developer-api <bundle-id> [options]   # certs + profiles from App Store Connect
match certs    remote-storage|apple-developer-api ...      # certificates only
match profiles remote-storage|apple-developer-api ...      # profiles only
match delete-profiles                                      # wipe installed profiles
match keychain create|unlock|lock|delete|import|find|list-certs
match encrypt <file> | decrypt <file>                      # ENCRYPTION_SECRET
match push <file>                                          # upload a file to S3 as-is
```

`match help <subcommand>` lists every option.

## Shared options

| Option | Values | Default |
|---|---|---|
| `--type` | `AppStore`, `Development`, `Notary` (Developer ID) | `AppStore` |
| `--platform` | `iOS`, `iPadOS`, `tvOS`, `watchOS`, `visionOS`, `macOS`, `macCatalyst` (repeatable) | `iOS`, `macOS` |
| `--certificate` | `cer`, `p12` (repeatable) | both |
| `--team-id` | Apple team ID | none |
| `--keychain` | keychain name; omitted = current default keychain | `login.keychain` |
| `--keychain-password` | | `KEYCHAIN_PASSWORD` |
| `--p12-password` | password of the stored `.p12` | `P12_PASSWORD` |
| `--directory` | where files are downloaded/decrypted; a real install uses a private per-run subfolder, removed at the end even on failure; `--dry-run` leaves the files here | temp dir |
| `--dry-run` | download + decrypt + list, install nothing | off |
| `--verbose` | debug logs for each step | off |

S3-only options (`remote-storage`): `--endpoint`, `--access-key-id`, `--secret-key`, `--bucket`,
`--region`, `--client-timeout`, `--system-type default|fastlane|optimized` (default `optimized`).

## Environment variables

| Variable | Used for |
|---|---|
| `AWS_S3_ENDPOINT`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_BUCKET_NAME`, `AWS_REGION`, `AWS_S3_CLIENT_TIMEOUT` | S3 connection |
| `ENCRYPTION_SECRET` | decrypt files fetched from S3, `match encrypt/decrypt` |
| `KEYCHAIN_PASSWORD` | create/unlock the target keychain |
| `P12_PASSWORD` | import `.p12` files |
| `APP_STORE_CONNECT_API_KEY_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_KEY_ID`, `APP_STORE_CONNECT_API_KEY_KEY` (+ `APP_STORE_CONNECT_API_KEY_IS_KEY_CONTENT_BASE64`) | App Store Connect API (`apple-developer-api`) |
| `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_PRIVATE_KEY` | legacy fallbacks of the above |

## What `match install remote-storage` does

1. Resolve `KEYCHAIN_PASSWORD` and `P12_PASSWORD`. Fail before any side effect if missing.
2. Prepare the keychain (`--keychain`, default `login.keychain`):
   - the default keychain is used as-is;
   - any other existing keychain is removed from the search list and deleted, then recreated,
     kept unlocked for 1 h, set as default, unlocked, and added to the user search list.
3. List every key in the bucket, keep the ones matching the certificate regex for `--type`,
   `--platform` and `--certificate`, download them into a private per-run subfolder of
   `--directory` (mode `0700`) and decrypt each with `ENCRYPTION_SECRET`. `--dry-run` downloads
   into `--directory` itself and leaves the files there.
4. Import `.cer` files first, then `.p12` files (with `P12_PASSWORD`), into the keychain, granting
   access to `codesign`/`security`. When a named keychain received a `.p12`, apply the Apple
   partition list so `codesign` does not prompt.
5. List the bucket again, keep the profiles matching `<type>/<bundle-id>/`, download, decrypt, and
   move them into `~/Library/Developer/Xcode/UserData/Provisioning Profiles/` (same file name as in
   the bucket; an existing file is replaced).
6. Print a report (installed/replaced profiles, imported certificates, keychain identities).
7. Set the key partition list again and make the keychain the default one.
8. Delete the per-run subfolder and everything fetched into it. This also runs when an earlier
   step fails; `--directory` itself and anything else in it are never touched.

`apple-developer-api` replaces steps 3 and 5 with an App Store Connect export of the existing
certificates and profiles of `<bundle-id>`; nothing is encrypted in that path.

## Bucket layout (`--system-type`)

`<anything>` is any key prefix (for example a team ID folder).

| System type | Certificates | Profiles |
|---|---|---|
| `optimized` (default) | `<anything>/certs/<Type>/<cert-type>.(cer\|p12)` | `<anything>/<Type>/<bundle-id>/<file>.(mobileprovision\|provisionprofile)` |
| `default` | `<anything>/certs/<cert-type>/<file>.(cer\|p12)` | `<anything>/<Type>/<bundle-id>/<file>.(mobileprovision\|provisionprofile)` |
| `fastlane` | `<anything>/certs/<cert-type>/<file>.(cer\|p12)` | `<anything>/profiles/<Type>/*<bundle-id>*.(mobileprovision\|provisionprofile)` |

`<Type>` is `AppStore`, `Development` or `Notary`. `<cert-type>` depends on type and platform:

| Type | iOS-family | macOS / Catalyst (adds) |
|---|---|---|
| `Development` | `apple_worldwide_developer`, `development` | `apple_worldwide_mac_developer`, `mac_developer` |
| `AppStore` | `apple_worldwide_distributor`, `distribution` | `mac_app_distribution`, `mac_installer_distribution` |
| `Notary` | `apple_worldwide_notary`, `developer_id_application`, `developer_id_installer` | |

## Encryption format

`openssl enc -aes-256-cbc -pbkdf2 -md md5 -a` with `ENCRYPTION_SECRET`: PBKDF2-HMAC-MD5,
base64 output starting with `U2FsdGVkX1` (`Salted__`). This is **not** fastlane's format; see the
comparison document.

## Typical CI usage

```bash
export KEYCHAIN_PASSWORD=... P12_PASSWORD=... ENCRYPTION_SECRET=...
export AWS_S3_ENDPOINT=... AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... AWS_BUCKET_NAME=...

match install remote-storage com.example.app --type AppStore --platform iOS \
    --keychain build.keychain --verbose

# ... xcodebuild archive ...

match keychain delete build.keychain
```

Use `--dry-run --directory ./out` first to see which bucket keys the regex selects.
