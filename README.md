# Mahfil app

Flutter (Android + iOS) app with a Supabase backend, built from the Mahfil app design document.

```
mahfil_app/
├── supabase/schema.sql      Database tables, security rules, 64 districts, banner storage
├── tool/setup_platforms.py  Creates android/ and ios/ and adds the Maps key + permissions
├── lib/
│   ├── main.dart
│   ├── config.dart          Supabase settings (passed in at run time)
│   ├── strings.dart         All on-screen text in one place
│   ├── models/              Mahfil, District, AppUser
│   ├── services/            Login (auth_controller) and database (mahfil_repository)
│   ├── screens/             Login/sign-up/reset, Home, Khujun, Details, Add/Edit form,
│   │                        Amar mahfil, Account, Admin (Mahfils + Users tabs)
│   ├── widgets/common.dart  Listing card, district dropdown, shared bits
│   └── utils/bn_format.dart Bangla dates, times and digits
└── test/
```

## 1. Supabase (backend), about 10 minutes

1. Create a free project at https://supabase.com.
2. **SQL Editor → New query**: paste all of `supabase/schema.sql` and press **Run**.
   This creates the Users, Districts and Mahfils tables, the edit rules, the `banners` image bucket, and fills in the 64 districts.
3. **Authentication → Sign In / Providers → Email**: keep Email enabled and turn on **Confirm email**.
4. **Authentication → Email Templates → Reset Password**: the app resets passwords with a 6-digit code instead of a link. Replace the template body with something like:
   ```html
   <h2>পাসওয়ার্ড রিসেট</h2>
   <p>আপনার কোড: <strong>{{ .Token }}</strong></p>
   ```
5. **Project Settings → API**: copy the **Project URL** and the **anon public** key.

## 2. Google Maps key

In Google Cloud Console, create a project, enable **Maps SDK for Android** and **Maps SDK for iOS**, then create an API key. Restrict it to those two APIs and to your app's package name and bundle ID. Check Google's current pricing and free limits before launch.

## 3. Run the app

You need Flutter installed (https://docs.flutter.dev/get-started/install).

```bash
cd mahfil_app
python3 tool/setup_platforms.py YOUR_GOOGLE_MAPS_API_KEY   # creates android/ and ios/, adds key + permissions
flutter pub get
```

Create `env.json` (don't commit it):

```json
{
  "SUPABASE_URL": "https://xxxx.supabase.co",
  "SUPABASE_ANON_KEY": "eyJ..."
}
```

```bash
flutter run --dart-define-from-file=env.json
```

Release builds:

```bash
flutter build appbundle --dart-define-from-file=env.json   # Play Store
flutter build ipa       --dart-define-from-file=env.json   # App Store (needs a Mac)
```

### Get an APK without installing Flutter (GitHub builds it)

1. Create a **private** repository on GitHub and upload this whole `mahfil_app` folder, including the hidden `.github` folder.
2. In the repository, open **Settings → Secrets and variables → Actions → New repository secret** and add three secrets:
   - `SUPABASE_URL`: your Project URL
   - `SUPABASE_ANON_KEY`: your anon public key
   - `MAPS_API_KEY`: your Google Maps key
3. Open the **Actions** tab → **Build APK** → **Run workflow**. The build takes about 10 minutes.
4. Open the finished run and download **mahfil-app-apk** at the bottom. Unzip it to get `app-release.apk`, copy that to your phone and install it (allow "install unknown apps").

This APK is signed with a test key, which is fine for installing on phones and sharing directly. To publish on the Play Store you need your own signing key: see https://docs.flutter.dev/deployment/android.

## 4. Make yourself admin

Sign up in the app, click the link in the verification email, then run this in the Supabase SQL Editor:

```sql
update public.users set role = 'admin' where email = 'you@example.com';
```

Log out and log back in. The **Admin** tab appears in the bottom bar. From the Users tab you can then make other people admin or block them.

## How the design document's rules are enforced

All of these are enforced in the database (row-level security and triggers), so they hold even if someone bypasses the app.

| Who | Can do |
|---|---|
| Not logged in | See the list, search by district/date, open details, Direction, Share |
| Logged-in user (email verified, not blocked) | Add a mahfil; on **their own** mahfil, change only the banner, date and time |
| Admin | Edit every field of any mahfil, delete mahfils, make users admin, block/unblock users |

- New mahfils appear in the list immediately, with no approval step.
- Expired mahfils stay in the list. In place of the date, the card shows **Expired** in red.
- The "this week" filter runs Saturday to Friday.
- An admin can't block or demote themselves, so the app can't end up with no admin.

## Changing things

- **Wording:** all text is in `lib/strings.dart`.
- **Owner can edit more fields:** remove the field from `guard_mahfil_update()` in `schema.sql` (run it again), and change `fullEdit` in `lib/screens/mahfil_form_screen.dart`.
- **Owner can delete their own mahfil:** change the `mahfils_delete` policy to `using (created_by = auth.uid() or public.is_admin())`.
