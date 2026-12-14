# eQOURSE Work for iPhone

The iPhone app uses the same production attendance and approved Google accounts as the web and Android apps. The bundle ID is `com.eqourse.work`.

1. In the `eqourse-work` Google Cloud project, open **Google Auth Platform → Clients → Create client → iOS**. Name it **eQOURSE Work iOS** and enter `com.eqourse.work` as the bundle ID. Copy the iOS client ID.
2. On a Mac with Flutter, CocoaPods, and Xcode, sign in to Xcode with an account on the eQOURSE Apple Developer team. Register the bundle ID and create an iOS app record for **eQOURSE Work** in App Store Connect.
3. In the `horilla_mobile` folder, set the two values below and build. Use a higher build number for later TestFlight uploads.

   ```sh
   export EQOURSE_APPLE_TEAM_ID='YOUR_APPLE_TEAM_ID'
   export EQOURSE_GOOGLE_IOS_CLIENT_ID='YOUR_IOS_CLIENT_ID.apps.googleusercontent.com'
   bash tool/build_ios.sh 21
   ```

4. Open the archive under `build/ios/archive/` in Xcode Organizer, then choose **Distribute App → App Store Connect**. After Apple processes the build, invite employees through an external TestFlight group. Apple reviews the first external build.
5. On a real iPhone, check Google sign-in, first-time photo enrollment, precise location and camera permissions, and a full check-in and checkout. Confirm the attendance record and timer before sharing the build.

During the first week, iPhone users can open [eQOURSE Work](https://work.eqourse.com/) in Safari and choose **Share → Add to Home Screen**.
