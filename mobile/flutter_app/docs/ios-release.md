# iOS releases

The [iOS release workflow](../../../.github/workflows/ios-release.yml) uses a
GitHub-hosted Mac to build and sign an IPA for the App Store Connect app with
bundle ID `ai.fiverays.xieqi`. You can configure and run it from Linux.

## Set up signing

1. Use an existing Apple Distribution certificate if you have its private key.
   Otherwise, on Linux, create a private key and certificate signing request in
   a private directory outside the repository:

   ```bash
   umask 077
   openssl req -new -newkey rsa:2048 -keyout distribution.key -out distribution.csr
   ```

   Use the CSR to create an **Apple Distribution** certificate in [Certificates,
   Identifiers & Profiles](https://developer.apple.com/account/resources/certificates/list).
   Download it as `distribution.cer` and package it with the key. Choose a
   strong export password when prompted.

   ```bash
   openssl x509 -inform DER -in distribution.cer -out distribution.pem
   openssl pkcs12 -export -in distribution.pem -inkey distribution.key \
     -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 -out distribution.p12
   ```

2. Create and download an [App Store Connect provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile)
   for `ai.fiverays.xieqi` using the same distribution certificate. Save it as
   `Xieqi.mobileprovision`.
3. In the GitHub repository, create an Actions environment named `ios-release`.
   Under **Deployment branches and tags**, restrict it to `main`. Store the
   signing assets as environment secrets. The existing distribution certificate
   and its password can be reused; the new bundle ID requires a fresh profile.
   With GitHub CLI on Linux:

   ```bash
   base64 -w0 distribution.p12 | gh secret set --env ios-release SANQI_IOS_CERTIFICATE_BASE64
   base64 -w0 Xieqi.mobileprovision | gh secret set --env ios-release XIEQI_IOS_PROFILE_BASE64
   gh secret set --env ios-release SANQI_IOS_CERTIFICATE_PASSWORD
   ```

   Enter the PKCS#12 export password at the prompt. Keep a secure backup of the
   private key and certificate. Base64 is an encoding, so treat its output as
   private too.

## Enable optional upload

In App Store Connect, create a [team API key](https://developer.apple.com/documentation/appstoreconnectapi/creating-api-keys-for-app-store-connect-api)
under **Users and Access → Integrations → App Store Connect API**. The
**Developer** role can upload builds. Download the `.p8` file and note the Key
ID and Issuer ID. If an existing team key already has access, you can reuse it.
The workflow keeps these environment secret names:

```bash
gh secret set --env ios-release SANQI_ASC_KEY_ID
gh secret set --env ios-release SANQI_ASC_ISSUER_ID
base64 -w0 AuthKey_YOUR_KEY_ID.p8 | gh secret set --env ios-release SANQI_ASC_KEY_BASE64
```

## Run the workflow

In GitHub, open **Actions → iOS release → Run workflow** on `main`. Enter a
positive build number higher than any already uploaded for this version.
Leave **Upload the signed IPA to App Store Connect** unchecked on the first run
to verify signing. Download the IPA from the **xieqi-ios-release** artifact on
the run page.

When ready, run again with upload checked. You can reuse the build number if
Apple has never accepted a build with that number for this version. After
[Apple processes the upload](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds),
the build appears in App Store Connect for TestFlight. App Store review is
submitted separately.
