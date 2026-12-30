# Scramble

Neon arkadna svemirska pucačina u Flutteru za **web (PWA)** i **Android** —
duhovni nasljednik klasika: leti desno kroz šest faza (otvoreni teren, planinski
klanac, špilja, duboka špilja, neprijateljska baza i raketna baza), pazi na
gorivo, uništava topove i spremnike goriva te na kraju ruši raketu. Nakon
šest faza krug počinje iznova, brže i teže.

## Pokretanje

```bash
flutter pub get
flutter run -d chrome          # web
flutter run -d <android-id>    # Android
```

## Build

```bash
flutter build web --release --no-web-resources-cdn
flutter build apk --release --target-platform android-arm64
```

## Deploy (Cloudflare Pages)

Produkcija: **https://scramble.working-pig.com** (Android preuzimanje:
**https://scramble.working-pig.com/download/**).

Web build se deploya automatski na svaki push u `main` preko
`.github/workflows/pages.yml` (Flutter build + `wrangler pages deploy`).
Android APK se gradi lokalno skriptom `tool/release.ps1` (stabilan potpis) i
tada se zajedno s web buildom objavljuje na `/downloads/scramble-<verzija>-<sha>.apk`
i `/downloads/scramble-latest.apk`; CI ga samo preuzme s produkcije kako ga novi
deploy ne bi obrisao.

Jednokratna postavka:

1. GitHub → **Settings → Secrets and variables → Actions** dodaj:
   - `CLOUDFLARE_API_TOKEN` (template *Cloudflare Pages — Edit*)
   - `CLOUDFLARE_ACCOUNT_ID`
2. Custom domena: Pages projekt `scramble` → **Custom domains** → dodaj
   `scramble.working-pig.com` (domena je na Cloudflareu, DNS se postavlja automatski).

Ručni deploy s lokalnog stroja (koristi `wrangler login` vjerodajnice):

```powershell
powershell -ExecutionPolicy Bypass -File tool\release.ps1
# ili samo web:
flutter build web --release --no-web-resources-cdn
npx wrangler@4 pages deploy build/web --project-name scramble --branch main
```

## Kontrole

- **Dodir:** povuci prstom po ekranu za kretanje gore-dolje i lijevo-desno.
- **Gumbi LASER i BOMBA:** drži za neprekidnu paljbu, odnosno bombardiranje (radi i mišem).
- **Tipkovnica:** strelice ili W A S D za kretanje, `Space` za laser, `X` za bombu, `P`/`Esc` za pauzu, `Enter` za nastavak/nova igra.
- **Miš:** povuci za kretanje, klikni gumbe za oružje.

## Pravila

- 6 faza po krugu, nakon toga novi krug s većom brzinom skrolanja i žešćim napadima.
- Gorivo se stalno troši; kad padne na nulu gubiš život. Spremnici goriva daju +36.
- 3 broda; sudar s terenom, neprijateljem ili projektilom košta život. Nakon
  gubitka slijedi kratka neranjivost, a svakih 10 000 bodova dobivaš dodatni život.
- Bodovi: NLO tanjur 40, samonavodeća raketa 50, vatrena kugla 30, top 80,
  spremnik goriva 100, raketa na kraju 6. faze 1000 (4 pogotka). Završetak faze
  donosi bonus 150 × krug, a cijeli krug dodatnih 400 × krug.
- Sadržaj faza deterministički generira `StageGenerator(seed: 1981)`.

## Izgled

Igra ima dva vizualna stila. **Zadani** je **klasični** izgled približen
originalnom Scrambleu (1981.): tamno plavo nebo u otvorenim fazama, zasićeni
obojani teren sa svijetlim nazubljenim rubom, ciglene kolone u bazama, šarene
piksel zvijezde, krupni piksel sprajtovi te originalni HUD (`1UP`,
`HIGH SCORE`, tablica `1ST`–`BASE`, `FUEL`/`OIL` traka s prugama i mali
brodovi za živote) uz CRT linije. Drugi je **neonski** (svemirska pozadina,
gradijenti i sjaj). Izbornik, postavke i pauza ostaju neonski. U
**Postavkama** prekidač „Klasični izgled” uključuje/isključuje klasični stil.

## Zvuk

Retro efekti (laser, bomba, eksplozija, pogodak, gorivo, nova faza, raketa,
dodatni život, game over, rekord, klik) generiraju se skriptom i uključeni su u
`assets/audio/`. Zvuk se može isključiti u postavkama.

```bash
python tool/generate_audio.py   # ponovno generiranje WAV datoteka
python tool/generate_icon.py    # ponovno generiranje ikona (PIL)
dart run flutter_launcher_icons # Android/Web ikone iz assets/icon/
```

## Struktura

```
lib/
  core/          tema, audio, postavke, pohrana
  game/          config, modeli, generator faza, engine, painter
  features/      home, game, history, settings, how_to_play
  widgets/       neon gumbi, staklene ploče, zvjezdana pozadina
```

Igra koristi fiksni logički svijet 960×540 (landscape) koji se skalira na ekran.
Logika je odvojena od UI-a (`GameEngine.update(dt)`), pa se može testirati bez
widgeta.

## Spremanje

Najbolji rezultat, povijest od **20 najboljih rezultata** (poredanih po rezultatu,
pa krugu, pa fazi, pa datumu) i postavke (zvuk, vibracija, smanjeni efekti,
klasični izgled) spremaju se lokalno preko `shared_preferences`. Povijest je dostupna na početnom
ekranu gumbom **POVIJEST REZULTATA**, a stariji pojedinačni rekord automatski se
migrira u povijest.
