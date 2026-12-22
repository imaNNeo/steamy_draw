# Steamy Draw (بخار روی عکس)

Put steam on a photo, draw on it with your finger, and watch the water run down.

## Run it

Needs Flutter 3.47 or newer.

```sh
flutter run                # phone
flutter run -d chrome      # web
flutter test
```

## How it is laid out

- `lib/editor/engine`: the glass. `GlassController` holds the state,
  `GlassRenderer` paints it for both the screen and the saved picture. Geometry
  is in photo pixels everywhere. `SteamStyle` holds the numbers that make one
  steam differ from another. `GlassCache` only speeds up the screen.
- `lib/editor/widgets`: the canvas and its controls.
- `lib/editor/sharing`: saving and sharing the finished picture. `PictureOutlet`
  hides the difference between a phone and a browser.
- `lib/data`: built-in pictures and steam looks, from `statics/app_data.json`.
  The file ships inside the app, and new entries on the `master` branch reach
  installed apps without a release.

## Release signing

Create `android/key.properties` (never committed) with `keyAlias`,
`keyPassword`, `storeFile` and `storePassword`. Without it, release builds are
signed with debug keys and cannot update the store app.
