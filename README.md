# Steamy Draw (بخار روی عکس)

Put steam on a photo, draw on it with your finger, and watch the water run down.

## Run it

Needs Flutter 3.47 or newer.

```sh
flutter run                # phone
flutter run -d chrome      # web
flutter test
flutter test --enable-impeller test/glass_renderer_test.dart   # as Android paints
```

## How it is laid out

- `lib/editor/engine`: the glass. `GlassController` holds the state,
  `paintGlass` paints it for both the screen and the saved picture. Geometry is
  in photo pixels everywhere. `SteamStyle` holds the numbers that make one steam
  differ from another. `GlassLayers` keeps two pictures: the untouched steam
  (`shaders/steam.frag`) and a `WipeMask` of what was wiped. `shaders/glass.frag`
  puts them together and draws the ragged wet borders.
  Typed text is laid out by `FingerText` and traced into a `TextShape`, so that
  letters are ordinary marks.
- `lib/editor/widgets`: the canvas and its controls.
- `lib/editor/sharing`: saving and sharing the finished picture. `PictureOutlet`
  hides the difference between a phone and a browser.
- `lib/data`: built-in pictures and steam looks, from `statics/app_data.json`.
  The file ships inside the app, and new entries on the `master` branch reach
  installed apps without a release.

## Adding a steam

Add an entry to `steams` in `statics/app_data.json`. Only `slug` is required;
give it a Persian `name` too. `landscape` and `portrait` are pictures of water on
glass (one of them is enough, none is plain fog), and `style` holds the numbers
explained in `SteamStyle`. Keep existing slugs: a server entry with the slug of a
bundled steam is ignored. `tool/make_steam_textures.py` draws the textures that
are not photos.

## Handwriting fonts

Both handwriting fonts in `assets/fonts` are under the SIL Open Font License,
see `assets/licenses`. They are single weights of variable fonts:

- [Mikhak](https://github.com/aminabedi68/Mikhak)
- [Playpen Sans Arabic](https://github.com/google/fonts/tree/main/ofl/playpensansarabic)

`tool/make_handwriting_fonts.py` makes them from the originals, cut down to the
characters listed in `WritableText`. Letters that an original lacks (Turkish
ğ and ş in Mikhak, Azeri ə and Kurdish ẍ in both) are put together from its own
parts. To add a letter, change the list and run the script again.

## Release signing

Create `android/key.properties` (never committed) with `keyAlias`,
`keyPassword`, `storeFile` and `storePassword`. Without it, release builds are
signed with debug keys and cannot update the store app.
