# Employee Android releases

Use the existing `eQOURSE/horilla-hr-mobile` repository. Promote by pull request
from `develop` to `staging` to `production`. Staging compiles the Android app;
production publishes validated builds of `com.eqourse.work` to Google Play
Internal Testing. Use the same internal track for rollback. Published versions
are recorded with annotated tags. Signed builds are distributed through Play.

In Play Console, add the employees' Google accounts as internal testers and
share the opt-in link. Employees accept it once and then use the Play Store
to install the app and receive updates. Keep the app's normal work-account
access controls enabled.

Before enabling the publisher, install or update an existing employee APK from
the Play opt-in link on a pilot device. Confirm package name, Play signing
certificate, prior APK signing certificate, and the installed version code.
Different signing certificates can require a one-time reinstall. Register the
Play app-signing certificate with Google OAuth and test work sign-in, attendance,
and updates. Set the app version above the highest version installed by APK.
Keep the existing signing keys available in approved private storage.

Set the release keystore and passwords, Google Play publisher credential, and
Google server client ID in the restricted GitHub production environment. Limit
the publisher to this app and its testing releases. Set the repository variable
`MOBILE_INTERNAL_RELEASE_ENABLED=true` only after the pilot succeeds. The same
publishing queue protects version allocation for release and rollback. Avoid
manual uploads while a workflow is publishing.

Other apps can use a separate public release process under the appropriate
Play developer account, with their own package, signing, testing, and review.
