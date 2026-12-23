# Map & Location

## Overview

The Map feature is a full-featured node-location visualization and radio-planning tool built on OpenStreetMap tiles. It is one of the three primary views accessible from the QuickSwitchBar.

## How to Access

- **QuickSwitchBar tab 2** (rightmost) from Contacts or Channels
- **Deep-link from a chat message**: Tapping a shared location pin in a chat opens the map centered on that pin
- **View on map in a location card**: Opens the built-in map at the shared coordinates, with a back arrow to return to the channel or DM. Internal map links and supported Google Maps coordinate links use this same view. See [Sharing your location](chat-and-messaging.md#sharing-your-location).
- **Settings → Offline Map Cache**: Opens the tile cache management screen

## What the Map Displays

### Self Location (Purple, Green, or Blue Dot)

Your position appears as an Apple Maps-style location dot with a white rim and a soft colored halo. An explicitly set location takes priority; otherwise the map prefers valid radio coordinates, then the phone:

- **Purple**: Using a location you chose with **Set as my location** or saved through Settings → Location. This override is remembered for the connected radio and takes priority in both the map and location sharing from direct/channel chats.
- **Green**: Using radio location.
- **Blue**: Using phone/device location because the radio has no position of its own. Allow the app to access your device's location when prompted. The pin follows device location updates while the map is active.

#### Sharing the phone's location with the radio

If you have not set a location by hand, the app sends this phone's location to the radio when you connect, and then every 5 minutes if the phone has moved 25 m or more. A phone that stays put sends it every 10 minutes, so that the radio knows it is still current: MeshUSF firmware calls it old after 15 minutes without news. If no fresh position arrives within 30 seconds, the app uses the device's last known position, from the past 5 minutes on a phone or the past 30 minutes on a computer (computers locate by Wi-Fi, which can be slow). The radio stores it as its own location, so MeshUSF firmware can post it from the radio's Location menu without a phone in hand.

From then on the radio reports the phone's location as its own. The app recognizes it and keeps using the phone itself, which is more up to date, for the map (blue) and for sharing in chats. The map shows the radio's copy only while the phone cannot be found. Radios with GPS get the phone's location too, for when they have no signal, such as indoors; a radio's own GPS position takes over (green) as soon as it has one. Locations you set with **Set as my location** or Settings → Location are never overwritten (a saved 0,0, which means "no location", does not count, and neither does pressing Save in Settings → Location without changing the coordinates). After **Revert**, the phone's location is sent right away.

Turn this off in Settings → Map → **Share Phone Location with Radio**. Depending on the radio's advert location setting, its adverts may include the stored location.

The dot scales smoothly from **0.25 at zoom 2** to **0.75 at zoom 18**. Its white-rimmed center is 8–24 logical pixels wide, so it stays visible at world zoom and remains smaller than the former person marker. Its tap target stays 48 × 48 logical pixels at every zoom level. Zooming out never hides the self marker.

Tap your dot to show **Using set location**, **Using phone location**, or **Using radio location** in a small popup with a 50%-opaque background. Close it by tapping the dot again, tapping **X**, tapping anywhere else on the screen, or waiting three seconds. Tapping another screen control also closes it and performs that control's action; tapping inside the popup does not close it. Map drags remain interactive. **Center on my location** uses the same position and source color.

The purple popup includes **Revert** beside **Using set location**. Revert removes the override and requests fresh radio coordinates. It retains a newer radio fix when available, or restores the GPS fix saved before the override; without a known radio GPS fix, it clears the manually configured radio coordinates and resumes phone fallback. A radio error leaves the override in place so you can retry. Manual choices made before this source tracking was added have no saved origin record: choose **Set as my location** once again to enable the purple source and Revert.

![Purple set-location dot with its Revert action](../docs/screenshots/map-self-location-manual.png)

The map requests fresh radio coordinates when opened or resumed. GPS-enabled radios already refresh once per minute; while GPS is not reported, the map checks radio coordinates once per minute itself. In automatic mode, a valid radio update immediately replaces the phone position and turns the dot green. Phone updates cannot override radio coordinates. An explicit set location stays purple until reverted, even if radio fixes arrive. If the radio loses its valid position in automatic mode, the map resumes the phone fallback.

Location tracking stops when the map is closed or the app goes into the background. When switching away and returning to the app, the last known position stays visible while fresh coordinates are requested, avoiding a disappearing/reappearing dot. A disconnect clears this retained position. If neither source has supplied a usable location (for example, phone location permission is denied), the self marker is hidden and the rest of the map remains usable. The app retries while the map is active, once per minute, and immediately when resumed. This fallback only displays your location locally; it does not set or advertise the radio's position.

| Phone fallback | Radio location |
|---|---|
| ![Blue self pin using phone location](../docs/screenshots/map-self-location-phone.png) | ![Green self pin using radio location](../docs/screenshots/map-self-location-radio.png) |

These widget-test previews omit base-map tiles.

![Self-location dot stays visible at world zoom](../docs/screenshots/map-self-location-world-zoom.png)

### Contact / Node Markers (Color-Coded)
All contacts with known GPS coordinates are plotted:

| Type | Color | Icon |
|---|---|---|
| Chat user | Blue | Person |
| Repeater | Green | Router |
| Room | Purple | Meeting room |
| Sensor | Orange | Sensors |

Node name labels appear automatically at zoom level 14 and above.

### Shared Map Pins (Flag Icons)
Location pins shared in chat messages are displayed as flags:
- **Blue flag**: From a direct message
- **Purple flag**: From a private channel
- **Orange flag**: From a public channel

Tap a pin to see its info. Options to "Hide" (session only) or "Remove" (persistent).

### Highlighted Location Pin

When you open a location from chat, a colored pin-shaped icon marks it, with its visible pointed tip anchored to the location as you zoom. Tap the pin to show a small info card beside it. The card follows the pin as you pan and zoom, and the rest of the map stays interactive. Close a visible card with its close button, by tapping the highlighted pin again, or by tapping anywhere outside the card. Taps inside the card, its color-picker dialog, and map drags keep it open. An outside tap clears the selection, so zooming back in will not reopen a dismissed card.

The highlighted pin drawing and info card resize smoothly as you zoom, up to fixed minimum and maximum sizes. The whole card scales proportionally: its title, coordinates, Color button, close icon, padding, and border all grow or shrink together. Scroll inside the card when a long name, larger system text, or limited space puts an action below the visible area. The color-picker dialog opens at its normal size. Other zoom behavior, including clustering, keeps its existing rules. Pan the map to bring a card away from screen edges when needed.

An opened card normally stays visible at zoom **11.28 or higher** and hides below that cutoff. Tap a visible pin below the cutoff to open its card temporarily: panning or zooming in keeps it open; the next zoom-out ends that exception. A selected card can return when zooming back to 11.28 or higher. Closing it with X or a second pin tap clears the selection, so zoom alone will not reopen it. The pin itself still hides at the app's tracked zoom level of 5 or below; restoring the pin below the card cutoff requires another tap to show its card. Color changes are retained.

![Highlighted location card with a bold title and pill-shaped Color button](../docs/screenshots/map-pin-info-card.png)

| Compact card explicitly opened below the cutoff | Expanded card when zoomed in |
|---|---|
| ![Compact location card](../docs/screenshots/map-pin-card-compact.png) | ![Expanded location card](../docs/screenshots/map-pin-card-expanded.png) |

The location/name at the top of the card is bold. Tap the small pill-shaped **Color** button to open the color dialog. It has two rows of eight choices: 15 presets and **Custom** in the last position (row 2, column 8). On narrow screens, scroll the palette horizontally to reach every choice. The red presets are **Light red** (`#EF5350`) and **Rich red** (`#B71C1C`); amber and light blue are no longer presets.

Choose a preset or select **Custom** to use red/green/blue sliders or enter a six-digit hex color such as `#3366FF`. An invalid hex value disables **Apply** until corrected. **Apply** updates this pin and its card outline together; **Cancel**, Back, or dismissing the dialog discards the draft. Labels and tooltips follow the app language (English, Spanish, or French).

![Pin color dialog with fifteen presets and a final Custom choice](../docs/screenshots/map-pin-colors.png)

The widget-test preview above shows the preset dialog. Base-map tiles are omitted by the test harness.

![Custom pin color editor with hex input and red, green, and blue sliders](../docs/screenshots/map-pin-custom-color.png)

Color changes apply locally to the highlighted pin while that map screen remains open. Closing the info card preserves the choice; leaving and reopening the map starts with Light red. Other shared flags and node markers keep their existing colors. Saving pins and transmitting chosen colors are not implemented by this palette.

### Predicted / Guessed Locations

Many contacts on the mesh don't have GPS hardware, so the map has no explicit coordinates for them. Instead of leaving these contacts invisible, the app **infers an approximate position** by analyzing the repeater path the contact's messages travel through. These inferred positions are displayed as markers with a `not_listed_location` icon and a muted grey or colored border, visually distinct from confirmed-location markers.

#### Why guessed locations exist

In a mesh network, every message hops through one or more repeaters on its way to the destination. Each repeater in the path is identified by a prefix of its public key whose width is recorded with the path. If any of those repeaters have a known GPS location (because they advertise it), then a contact that routes through those repeaters must be somewhere within radio range of them. By combining the positions of multiple repeaters a contact is known to use, the app can place a rough marker near the anchors. This is a routing heuristic, not measured triangulation or a reliable estimate of physical location.

#### How the algorithm works

1. **Build an anchor index**: The app collects known Repeater and Room contacts that have a valid GPS position and indexes them by the public-key prefixes (1–3 bytes) that paths can use. Only contacts without GPS that were seen within the last 7 days are candidates for a guess.

2. **Walk each path**: For each candidate, the app takes its current path plus recent paths from `PathHistoryService`. Each path is walked hop by hop, starting from your own radio's position, and the last hop that resolves to an anchor is the repeater that heard the contact directly.

3. **Resolve ambiguity**: If several anchors share a hop's prefix (a hash collision), the hop resolves to the candidate nearest the previous hop that is within the maximum link range. Without a self position there is no reference point, so ambiguous prefixes are dropped and only unambiguous matches are kept. The maximum link range is the estimated LoRa range (computed from the current frequency, bandwidth, spreading factor, and TX power using a free-space path loss model), capped at a plausible 150 km.

4. **Vote and filter inconsistencies**: Each observed path contributes one vote for the anchor it ended on. Two anchors more than `2 × max link range` apart cannot both be in range of the same node, so outliers are removed; if no anchors agree, the most-voted anchor wins.

5. **Compute the estimated position**:
   - **Single anchor**: The contact is placed on a small circle (330m radius) around the repeater. The angle on the circle is deterministic — derived from an FNV-1a hash of the contact's public key — so the same contact always appears at the same offset, preventing markers from stacking on top of each other.
   - **Two or more anchors**: The position is the average of the anchor coordinates weighted by their vote counts, with a smaller offset radius (120m for 2 anchors, 80m for 3+) applied for visual separation.

6. **Assign confidence level**:
   - **High confidence** (2+ anchors): The marker border uses the node's type color (brighter border).
   - **Low confidence** (1 anchor): The marker border is rendered in a muted grey.

7. **Cache the result**: The computation runs in a background isolate and is cached using a key derived from the contacts' paths, anchor positions, path-history version, radio parameters, and your own position. The cache is only invalidated when any of these inputs change, avoiding recomputation on every UI rebuild.

#### How to read guessed locations on the map

- **Marker with `not_listed_location` icon**: This is a guessed position, not a confirmed GPS fix.
- **Colored border** (type color): Higher confidence — the contact was seen through 2 or more repeaters with known positions.
- **Grey border**: Lower confidence — based on a single repeater anchor only.
- Coordinates shown in the marker info dialog are prefixed with `~` to indicate they are estimated.
- Guessed locations can be toggled on/off in the map filter dialog (FAB → "Guessed locations" toggle).

## Map Interactions

### Zoom and Pan
Standard pinch-to-zoom (range 2–18). Initial camera position is calculated from the statistical spread of all plotted points.

### Tap on a Node Marker
Opens a dialog showing: type, path (hop chain), coordinates, last-seen time, and public key. Action buttons vary by type:
- **Chat nodes**: "Open Chat"
- **Repeaters**: "Manage Repeater"
- **Rooms**: "Join Room"

### Long-Press on Empty Map Area
Shows a bottom sheet with:
- **Share marker here**: Prompts for a label, then pick a DM contact or channel to send the location to. Wire format: `m:<lat>,<lon>|<label>|poi`
- **Set as my location**: Updates your radio's advertised location and remembers an explicit purple location override. Tap the purple self dot, then **Revert**, to return to automatic radio/phone positioning. The chosen point also takes priority when sharing your location in chats.

### Filter Dialog (FAB)
Toggle visibility of: chat nodes, repeaters, other nodes, guessed locations, discovery contacts, overlapping markers (stacked markers at similar coordinates), and shared map pins (flag markers).
Additional filters:
- **Key prefix filter**: Show only contacts whose public key starts with a given prefix
- **Last-seen time slider**: Exponential scale from near-zero to 6 months, with "all time" at the top end

### Legend Card (Top-Right)
Shows node count and pin count. Tappable to expand a legend of all marker types.

---

## Path Trace Map

### How to Access
- From the main map's radar icon
- From a contact's long-press menu → "Path Trace / Ping"
- From a message's path view → radar icon

### What the User Sees
A map with a polyline showing the route from your node through repeater hops to the target:
- **Green circles**: Hops with known GPS coordinates
- **Orange circles** (`~HH`): Inferred positions (no GPS but deducible from contacts)
- **Red endpoint**: Target contact with known GPS
- **Magenta endpoint**: Target with guessed position

A bottom panel shows each hop pair with SNR quality icons and total path distance. When multiple observed paths are available, a **Single / Combined** toggle appears at the top of the map. In Combined view, all paths are overlaid; shared segments are highlighted with a white halo and a path count badge appears on shared nodes.

The bottom panel also provides **packet animation controls**:
- **Animation toggle** (on/off)
- **Step back / Play / Step forward / Replay** buttons
- **Follow packet lock** — keeps the map camera centered on the moving packet dot
- **Speed selector** (0.5×, 1×, 2×, 4×)
- A live **"Hop x of y · from → to"** label that tracks the active segment

### How It Works
Sends a trace request frame over the mesh. The repeater network traces the path hop-by-hop and returns per-hop SNR data. For hops without GPS, positions are inferred by averaging GPS coordinates of contacts sharing that last-hop prefix.

---

## Line-of-Sight (LOS) Analysis

### How to Access
From the main map, tap the terrain/antenna icon.

### What the User Sees
A full-screen map with a draggable bottom sheet containing:
- **Elevation profile chart**: Terrain fill (green), LOS beam line (white), radio horizon line (yellow); obstruction points are marked as clickable dots on the chart
- **Status summary**: Clear (green), Marginal (amber, within 5 m of obstruction), or Blocked (red) with distance and clearance/obstruction amount
- **Options section** (collapsible): Node toggles, endpoint dropdowns, antenna height sliders (0–400 ft), Run LOS button

### Key Interactions
- **Long-press the map** to add custom endpoints (pushpin markers, renameable/deleteable)
- **Tap a marker** to select it as Point A or B; LOS runs automatically when both are set
- **Antenna heights** are adjustable for both endpoints
- **Map line** between endpoints is colored green (clear), amber (marginal), or red (blocked)
- Terrain elevation is fetched from the Open-Meteo API (21, 41, or 81 sample points depending on link distance, cached 24 hours)
- K-factor is adjusted per radio frequency from a baseline of 4/3 at 915 MHz

---

## Offline Map Cache

### How to Access
Settings → App Settings → Map Display → Offline Map Cache

### What the User Sees
- Map with a blue polygon overlay showing previously selected cache bounds
- Bounding box coordinates card
- **Cache Area** controls: "Use Current View" and Clear buttons
- **Zoom Range** range slider (3–18, dual-handle for min and max) with estimated tile count
- **Download progress** bar (when downloading)
- **Download Tiles** and **Clear Cache** buttons

### Key Interactions
1. Pan/zoom the map to the desired area
2. Tap "Use Current View" to capture the viewport as cache bounds
3. Adjust the zoom range slider
4. Tap "Download Tiles" (confirmation dialog shows estimated count)
5. Tiles are downloaded with up to 8 concurrent connections
6. Once cached, tiles are served without internet where supported by the cache backend. Select a Stadia Maps source with a configured API key for bulk offline downloads; OpenStreetMap is for live viewing/already cached tiles. Check the provider’s current terms and quotas.

---

## GPX Export

### How to Access
Settings → Export section

### What It Does
Exports contacts with GPS coordinates to a `.gpx` file via the OS share sheet. Three export options:
- **Export Repeaters**: Repeater and Room contacts with locations
- **Export Contacts**: Chat contacts with locations
- **Export All**: All contacts with locations

Each waypoint includes: name, lat/lon, type label, and public key hex.

---

## Location Data Sources

The map uses these location sources:

1. **Explicitly set self-location (override)**: Saved per radio when setting coordinates in the app. Used for the self dot, centering, main-map planning, and location sharing until reverted.
2. **Radio self-location (automatic preference)**: Read from the firmware device-info response. The protocol reports coordinates, not a separate fresh-fix status, so valid firmware coordinates remain preferred even if the radio is retaining an earlier fix.
3. **Phone/device self-location (fallback)**: Obtained through the operating system's location service when the radio has no valid position of its own. Requires location services and permission. Browser geolocation also requires a secure origin and browser support. It is used for the self dot, centering, and the main map's planning origin; mesh routing estimates continue to use radio coordinates.
4. **Remote node locations**: Extracted from advertisement packets received over the mesh. Encoded as integer lat/lon × 1,000,000.

## Regions and offline use

A [message region](regions.md) is a forwarding scope, not a coordinate or GPS boundary. The map does not establish that a sender is physically inside that region. Cached tiles can be used offline; uncached tiles and uncached LOS elevation lookups require internet.
