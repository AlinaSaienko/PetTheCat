# Box Shop launch (Glow Fluff) — App Store In-App Event

## Event text
- **Badge:** Major Update (alternative: New Season)
- **Event name (max 30):** New Cats in the Box Shop (24)
  - alternatives: Box Shop: Glow Fluff Is Here (28) · Surprise Box Cats Arrive (24)
- **Short description (max 50):** Collect new cat series from surprise boxes (42)
- **Long description (max 120):** The new Box Shop brings collectible cat series in surprise boxes. First up: Glow Fluff, 6 glowing cats and 1 secret. (116)
  - alternative: Surprise boxes with new cat series are in the shop! Start with Glow Fluff: 6 glowing cats to find, one of them a secret. (120)

## Other event settings
- **Purchase requirement:** In-App Purchase (boxes are $0.99, Glow Pass $3.99/week)
- **Deep link:** pocketpurr://shop (opens the Box Shop; already handled in ContentView.openLink)
- **Event card media (1920x1080):** event/box-shop-event-card-1920x1080.png
- **Event details media (1080x1920):** event/box-shop-event-details-1080x1920.png
- **Duration:** up to 31 days, starting when the Glow Fluff build is live.

Extra sizes (same scene, for featuring/nomination): event/box-shop-header-3840x1646.png, event/box-shop-search-1920x1280.png

## Screenshots (iPhone 6.9", 1320x2868)
1. screenshots/01-box-shop-1320x2868.png — "Collect cats from surprise boxes" / New series in the Box Shop. First up: Glow Fluff
2. screenshots/02-open-a-box-1320x2868.png — "Open a box, meet a glowing cat" / 6 cats to collect, 1 of them a secret

Prices on screenshot 1 are the US prices ($0.99, $3.99/wk) and the odds line is the app's real text.

## Re-rendering
source/event.html (?k=card|details|header|search) and source/screens.html (?k=s1|s2) use the app's GlowArt layers in source/a.
`node source/shoot.js source/event.html <outDir> card details header search`
