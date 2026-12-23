# DealDrop · local_deals_app

Keep this folder as your working copy. It uses Flutter and Dart for the app and a local Node.js API for MongoDB and the online catalog. Both Firefox and Android use the Dart files in lib/.

## First run on Windows

1. Extract the ZIP into a new directory. Open the folder containing pubspec.yaml in VS Code using File → Open Folder. Keep any older project folder separate.
2. Use your installed Flutter SDK (Dart 3.13 or newer, the original upload used Dart 3.14). Check that Node.js 24 and npm are available with `node -v` and `npm.cmd -v`. If missing, install Node.js from https://nodejs.org/ and restart VS Code.
3. In the VS Code terminal, run `.\start.cmd`. On the first run it calls setup.cmd to get Flutter and npm packages. Allow time for the initial download. If Flutter reports that plugins require symlink support, enable Windows Developer Mode and run setup.cmd again.
4. Keep both terminals running. Wait for Flutter to print the web address, then open http://127.0.0.1:8080 in Firefox. For a phone view press Ctrl+Shift+M and set the viewport to 390 × 844.
5. In Preferences check Connection. If the server started after the app, click Check again. Discover shows only Jumia deals. Initial imports can take a few seconds.

On subsequent days use the same `.\start.cmd` command. For Dart edits save the file, focus the Flutter terminal and press uppercase R to restart. For server edits stop the API with Ctrl+C in its window and run `npm.cmd start` from server/. To finish, stop both processes with Ctrl+C.

## Alternative for manual launch

If you prefer to keep both terminals inside VS Code, run `.\setup.cmd` once. Use Terminal → Run Task → DealDrop • Start both. Or use the commands below in two terminals starting at the project root. Use only one launch method at a time.

Terminal 1

~~~powershell
cd server
npm.cmd start
~~~

Terminal 2

~~~powershell
flutter run -d web-server --web-hostname=127.0.0.1 --web-port=8080
~~~

The F5 Firefox launch profile runs only Flutter. Start the backend separately first. The API accepts the web app on port 8080. Do not open web/index.html directly or use Live Server.

## MongoDB

The server defaults to mongodb://127.0.0.1:27017. A local MongoDB service must be running for database storage. The VS Code MongoDB extension is the client. Connect to that URI in the extension and open local_deals. The users collection contains accounts and password hashes. The profiles collection uses each account ID as the profile key. The old demo profile is ignored. The feeds collection holds the latest successful online import. To test persistence, save an offer, refresh the profiles collection and look under state.saved.

For another connection, copy server/.env.example to server/.env, edit MONGODB_URI and restart the backend. Keep passwords out of screenshots, source code and chat. Without MongoDB only guest browsing is available. Without Node there are no deals.

## Accounts and testing

With MongoDB running, create the administrator once in the project root using `node --env-file-if-exists=server/.env server/create-admin.js`. Keep the generated password private. This command refuses to overwrite an existing account. The administrator login is ayman@dealdrop.local. Public registration cannot create administrators. These email addresses are login names. There is no email verification or password recovery.

In Preferences, choose Create account for a regular user or Sign in for an existing one. Use 12–128 characters for your password. Guest favorites stay on this device and are separate from signed-in account data. JWTs are held in memory for up to one hour. A browser reload, server restart or new login requires signing in again. Sign out to revoke the current session.

Only a signed-in administrator can open Preferences → Admin tools. That screen has server diagnostics, registered account count, the city test catalog and a simulated alert. Test items never enter the live feed or your saved items. City is a preference and does not establish local Jumia availability. Keep this classroom server on localhost. Local source files and MongoDB must only be accessible to trusted developers.

## Files to edit

| File | Purpose |
| --- | --- |
| lib/main.dart | Navigation, layout, search, preferences and theme |
| lib/product_card.dart | Featured offer, cards and detail sheet |
| lib/catalog.dart | City and category choices |
| lib/deal.dart | Data model and DH formatting |
| lib/deal_store.dart | Alerts, favorites, preferences and API calls |
| server/server.js | Local API, MongoDB and scheduled refresh |
| server/feed.js | Jumia page selection and price parsing |
| lib/accounts.dart | Account forms and private testing screen |
| server/accounts.js | Authentication, authorization and profile storage |
| server/fixtures.js | Administrator sample products |
| server/test-images/ | Private test images |

Local prices and stores are illustrative. Jumia listings are online only. The server checks six pages every 15 minutes and imports up to 12 deals per page. Site changes or unavailable pages can reduce results. The open app checks for updates every 30 seconds. Alerts are in-app only. The admin test alert is isolated from the real alert inbox.

## Checks and Android

Run `dart analyze lib test` and `dart test/catalog_check.dart` from the project root. Run `npm.cmd test` in server/. To include MongoDB integration tests, set TEST_MONGO_URI to a local test server. Tests create and remove a separate randomly named database. Android Studio is unnecessary for Firefox. To run on an Android phone later, install the Android SDK command-line tools, required SDK packages and JDK separately. With USB debugging enabled on an authorized phone, use `adb reverse tcp:3000 tcp:3000` with the backend running, then select the phone using `flutter devices` and run `flutter run -d DEVICE_ID`. The debug app can connect to the local API over USB. The browser and APK from the previous project are separate builds and will not update when you edit this folder.
