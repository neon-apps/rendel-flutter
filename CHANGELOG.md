# Changelog

All notable changes to `rendel` (before 0.32.0, `neon_copilot`) are recorded here. The package follows
semantic versioning: while the version is below 1.0.0 a minor bump may carry a
breaking change, and each one is listed under **Breaking** with the edit it
asks of you.

## 0.119.0

### Added

- Who sees Rendel: the console's rule for the Mobile app chooses who gets the launcher. A person it leaves out gets no `RendelLauncher` (a `builder` of your own included), and `Rendel.open`, a follow-up, a push or a carried conversation opens nothing for them; a thread already open closes. Whether the person is signed in (named with `identify`) is decided at once. A rule that reads your API asks `GET /v1/audience` as the signed-in person, with `RendelConfig.userToken`. The answer is kept per person and rule for the next launch's first frame and asked again after ten minutes or when another person signs in; with none kept, the launcher waits up to 3 s, then shows. Nothing hides Rendel because a call failed. `Rendel.isEnabled` is false for a person left out, and the launcher still shows while they have a conversation with your team open. Nothing to change in your code.

## 0.118.3

### Fixed

- Whether the bubble draws a `RendelLauncher(builder:)` look or Rendel's round launcher is now decided from the look's own picture, not from how the app's layout sizes it. A look with a ground of its own (its solid pixels fill at least half the box around them, 32 points or more each way: a round or pill button) keeps its look however it is sized or centred, a circle inside a fixed `SizedBox` included; one with no ground (an icon over a word, an icon alone) gets Rendel's round launcher, a tab item centred in its cell included. Until the look has been pictured (1.5 s after it is first drawn), 0.118.2's rule stands in.

## 0.118.2

### Fixed

- A `RendelLauncher(builder:)` placed as a cell of the app's tab bar: once an answer opened a screen, the bubble drew the cell (an icon over a word, on no ground) floating over that screen, and back on the tab bar's screen the tab was gone until the thread was reopened. A launcher the app's layout sizes (tight constraints: a tab bar's cell, a list's row, an app bar's action) is now drawn as Rendel's round launcher in the bubble and where it is left after close; a launcher that sizes itself (a floating button, a positioned circle) keeps its own look. On a screen that places the launcher, the launcher stays where the app put it while the thread is in the bubble, and the bubble steps aside; a tap on it brings the thread back. The dragged launcher does the same.

## 0.118.1

### Fixed

- A field on a card that took the keyboard (a form's date or note, a choice card's own-answer box) stayed under the keyboard: the page's list ran on under it, so Flutter counted the field as on screen and did not scroll. The page's list, and a card opened over it, now end at the keyboard's top, and Flutter brings the focused field above it.

## 0.118.0

### Added

- `Rendel.handleLink(context, uri)` opens the thread on a conversation carried from your link or website (`rendel_handoff`), and `Rendel.continueIn('web' | 'link')` gives the address that carries one there. Each address works once, for ten minutes, and never carries who the person is.

## 0.117.0

### Changed

- The bubble the assistant shrinks into while a screen it opened is in front is now your app's launcher: your own `RendelLauncher(builder:)` widget, or Rendel's round launcher in Appearance's look. It was drawn in the assistant's colours, so an app with an orange button showed a black one (Blushy). Its size is the launcher's, not a fixed 56.
- Closed on a screen it opened, where your app places no launcher, the assistant leaves the launcher there, where the bubble was, until a screen that places one is in front again. Before, the button went with the conversation and the screen had no way back in. A screen your app opens itself gets nothing.

## 0.116.3

### Fixed

- The opening suggestions no longer cut a long title or line short with "…" (Blushy: "Bugün yakalanabilecek kup…"). Their type steps down with the card's width, from 17/15 at 329pt to 88% on the narrowest phones, and what still does not fit wraps.

## 0.116.2

### Fixed

- On iOS, a tap on the microphone followed at once by a second one closed the app (`EXC_BAD_ACCESS` in `AVAudioIONodeImpl::AUI`). The second press sent `listen` while the first was still opening, and the speech_to_text plugin, which runs each call on a thread of its own, built a second audio engine over the one still in use. The built-in recogniser now opens one press at a time: a press waits until the one before it is listening or has closed again.

## 0.116.1

### Fixed

- A photo sent with nothing typed is shown as the photo, over the screen while it is asked and beside its answer. It was shown under its file name (`image_picker_4607…jpg`). The file name still goes to the server as the message text, which needs one. `ConversationController.send` takes `shown`, the words drawn for the question when they are not the ones sent.

## 0.116.0
- `RendelSchema.file()` declares a parameter that takes a file the person attached in the conversation. The handler is given the attachment's id, and `Rendel.attachment(id)` returns the file (`RendelAttachment`), from this run's own uploads or, after a restart, from the server, which returns it only to the device that attached it. An action that took a photo used to open the gallery for one already in the chat.

## 0.115.0

### Fixed

- Voice mode no longer turns the screen black a moment after the microphone opens. iOS reports silence as minus infinity, and the loudness worked out from it was no number for the rest of the press, so the ring's ground and ticks painted black or not at all.
- The microphone listens for whole sentences. The recogniser was tuned for short replies, so a spoken question showed its words late and misheard more of them.
- The microphone opens sooner on each press after the first: the device's languages are looked up once, not before every press.
- A spoken question is sent marked as spoken, so the assistant reads a misheard word as what the person most likely meant in your app instead of answering it as written. `ConversationController.send` takes `spoken`.
- On the team's page, the card that says an email address was saved, or asks for its code, stays where the address was given. It moved under each new line, and read as the team writing again.
- A later conversation's email box on the same phone comes filled with the address the person gave there last, so one tap on Save gives it again; it asked from scratch each time. The address is kept on the phone for the person who gave it, never on the server, and signing out forgets it.
- On the team's page, a tap on the conversation or a drag through it puts the keyboard away. It stayed up until the send button was pressed with nothing written, hiding half the conversation and "I'm sorted".
- The example app goes to the server `--dart-define=RENDEL_API=…` names. Built for a phone, it went to `http://localhost:3200` whatever the define said: the address was read with a `String.fromEnvironment` that was not `const`, which reads no define in such a build.

## 0.114.0

### Changed

- Every opening suggestion is a row of the list under the greeting: its title over its line and a round arrow at the end, so people read all of them at once. The row of picture cards over the message box is gone, and `RendelSuggestionCard.image` is accepted and no longer drawn.

## 0.113.0

### Changed

- A confirmation card's details read like a `key_value` block's on a page: each label and value on one line, a hairline between rows, no white panel around them. Controls for values the person may change sit in the same rows.

## 0.112.0

### Changed

- Everything the assistant draws follows the conversation's language when the host's Material words are in another one: a calendar's heading names the month in full ("Aralık 2026"), and the times and dates on cards and in "What I remember for you" use the SDK's own words.
- Its text fields' copy and paste menu is in the conversation's language in that case ("Kopyala", "Yapıştır"); with matching Material words the platform's menu is unchanged.

### Added

- `RendelStrings.months`, and `menuCut`, `menuCopy`, `menuPaste`, `menuSelectAll`, `menuDelete`, `menuLookUp`, `menuSearchWeb`, `menuShare` and `menuScanText`, in every language the SDK ships.

## 0.111.0

### Changed

- Send on a form with a field still empty or wrong gives the keyboard to the first such field, so it comes into view, and the line over the button that counts them is in the conversation's language (it was English in every language).
- A form's dates are in the language the assistant is speaking. The host's Material words are used only when they are in that language: an app that loaded no Material translations showed "Dec 15" in a Turkish form.

### Added

- `RendelStrings.formToFix` and `formToFixMany`, in every language the SDK ships.

## 0.110.0

### Changed

- Voice mode is a ring that listens, in place of the sphere: 96 ticks that move with the voice over the app's ground, "Listening" once the microphone is open, and the words as they are heard. The message box stays under it, dimmed, its microphone wearing the ring's colours. Let go, the ring flies into the turn's pill, whose small ring replaces the spinner.
- A typed question shows the same pill: the box folds away once it is sent. A tap on the pill opens it again to type the next question meanwhile; with no microphone the box stays.
- A quick tap on the microphone shows how it is held, and frees it at once for the next press.
- While an answer is heard, a pill over the message box says **Reading aloud**, with a stop.

### Added

- `theme.voiceRing` from the console's Appearance › Voice ring: a preset or two to four of your colours. Without it the ring turns in your ground light's two colours, else your accent's family.
- `RendelStrings.readingAloud`, in every language the SDK ships; `RendelVoice.sounding`, true while a voice is heard.

## 0.109.0

### Changed

- A suggestion's line sits 4 points under its title on the opening's list, not 2.

## 0.108.0

### Added

- The console's line under each opening suggestion (Persona › Opening, `copilot.suggestionLines`) is drawn under the suggestion's words; a card in `RendelLook.suggestionCards` still wins (`RendelLook.cardFor`).

## 0.107.0

### Changed

- A handler's result over 32,768 characters of JSON (it was 16,384) no longer fails the action: its start goes, its longest list cut to its first items, with `_cut` telling the assistant there is more (`fit_result.dart`, held to the protocol's `fitResult`). The log still says `result_too_large`, with the action's name.

## 0.106.0

### Added

- The light behind the panel is set from the console: Appearance › Assistant screen › Behind the assistant publishes `theme.groundLight`, two colours (left, right) and a strength (`normal`, `soft`, `strong` or `off`). Soft is half of it, strong a deeper pastel of the same hue, off the plain ground. Its colours only give the hue, so a dark theme takes the light one's unless `themeDark` states its own; they win over `RendelLook.groundLight`. On `RendelTheme` as `groundLight` (`RendelGroundLight`, `RendelGroundStrength`).

### Changed

- No light over a backdrop: the host's own gradient is the ground, as the web SDK has drawn it.

## 0.105.0

### Changed

- While Support is on, the team is a row of the top bar's menu for as long as a conversation lasts ("{team} team"), not only once a conversation with them is open: in the middle of a conversation, the only way back to the team had been to close the assistant and open it again. The console's switch under Support, "In the assistant's menu, during a conversation" (on by default), takes the row out; the config then says `menu: false` under `support`, kept in the cache with the team's name. With Support off the row is not drawn.

## 0.104.0

### Added

- After each request the SDK sends one `turn_timing` event to `/v1/events`:
  the request's id and how many milliseconds each step took on the device
  (until the request left, its first event, first block, first words and end,
  and how long the device's own reads then took). Numbers only. Rendel keeps
  them beside its server's own, to see where a person waits.

### Fixed

- A message sent while an answer is still being written goes once that answer is done; Send stays live for it. Pressed then, Send and Enter did nothing, and the person had to send it again. What is typed and not sent stays in the box, and at rest the field shows it. A suggestion tapped, or words heard, no longer wipe what was typed in the box.
- The team's page reads in one language. Over a conversation answered in Turkish on an English phone, the page's own words were Turkish and the server's lines on it English ("Away", "The team will reply as soon as they can…"), its times on a 12-hour clock. The SDK's requests now name the language its words are drawn in, and the page's times follow that language's clock and the phone's own 24-hour setting.
- An `identify` the server took and bound to nobody is logged as `identify_refused`, with the server's reason (`identify_unsigned`): an id without `userHmac` on an install that has not been that person. The person had become an anonymous visitor, held to the anonymous limit, with nothing in the log.
- A question refused for the key (`invalid_key`) or, in a web build, the website (`origin_not_allowed`) reads "The assistant stopped responding." in the person's language and stays on screen, with no Try again; the server's sentence for the developer goes to the log only. A web build on a website the key does not list hides the launcher, as an unknown key does.
- The log line for a key that is refused says where the keys are (Settings → Keys & environments) and no longer "Copy beside Test": a release build carries the live key, and the line sent a developer to the other one.
- A page whose first line runs past 200 characters sets no lede: it is read at the body's size from the start, as on the web. Two hundred words filled a phone at 21pt, and a card's long summary was five lines centred.
- The opening's day is in the language the SDK's words are in, as the web's is: with `languages: ['tr']` on an English phone it read "Fri, Nov 20" over Turkish words. English words keep the phone's own date.
- The line a write leaves with no card (action_done) is a soft white line with a card's shadow, and its Undo a soft fill; neither has an outline any more.
- A list row whose status pill says 'On the way' no longer opens its line with 'On the way ·' as well.
- A suggestion card at the foot of a page no longer writes its emoji twice: at the end of its words and again in the round beside them. An icon's name (cart) is left in the words.
- The Test mode badge is one look in both SDKs: the theme's soft tone with its words in ink. The web SDK drew it beige, against a lilac or green theme; Flutter drew an outline in the accent.
- A card's detail no longer draws its first action twice: lit beside the microphone, it is left out of the actions on the page (a product page showed 'Add to cart' as a button and again as the pill under it).
- A tap on the microphone ('Hold the microphone while you speak') and a microphone that heard nothing are said in the quiet line over the composer, as the web SDK says them, not in the error strip with its red mark; a refused microphone keeps the strip and its Open settings.
- While a field of a card on the page has the keyboard (a rating's comment, a form), the composer steps aside, so two boxes no longer stand over the keyboard with the card's Send half under the composer; it comes back when the field lets go.
- While the top bar's menu is open, a tap anywhere on the page beside it only shuts the menu; it pressed what was under it, and a suggestion was sent unasked.
- After Undo is tapped, 'Undoing…' and then 'Undone' each rise in where the button stood, in both SDKs; a line read back already undone stands still. Off under reduced motion.
- A table draws no column that no row fills: a plan table's last column, 'You save per seat per year', ran off the plate with nothing under it.
- A figure in a row of three is set smaller when it does not fit its third, instead of cut: a month's total read 'A$130,...' beside a whole '5' and 'A$26,14'.
- Answer text drops a bold or highlight mark that has no partner and hugs a word on one side, and the backslash before a quote: a product's description read 'yapılan ==\"satır arası bir çörek gibi** bir'. An equation such as a == b stays as written.
- A page leaves out a card with nothing in it (a facts card with no rows drew only its title or its fallback words) and a heading with nothing of its own under it: one before another heading, before the suggestions, or last on the page.
- A hand-over to your team opens the team's page after an answer has opened a screen of your app. The page Rendel was opened from could be gone by then, and the team's page, the handoff and the menu's team row then opened nothing while the question left the thread. The team's page is drawn in the conversation's language, as the thread under it is, not in the phone's.
- A confirmation card says "Confirmed" only once the server has the tap. While it is on its way the card's buttons rest; a tap that never got there (offline) leaves the card open with "That did not send, so nothing was done", and Confirm is the retry, so no second card asks for the same thing. A handler that reports a failure, or a write the server ran at the tap and that failed, draws "Didn't go through", never "Confirmed". Only a tap that did not get there, or a busy or down server (429, 5xx), is "did not send": a server that refused the card for good (the app suspended, the key revoked, the card unknown here) draws "Didn't go through" with the server's words under it, or the plain failure, and no retry. A new conversation started while the tap was on its way stays new.
- A cart card whose quantities were changed on the card says the app's cart has not changed yet, and which button changes it, until that button is pressed: the steppers had read as changing the cart itself.
- A question that never reached the server (offline) stays on screen over "Your message did not send. Check the connection, then try again." and its Try again; it had gone from the screen under "The connection dropped before the answer finished", which no answer had started.
- Start a new conversation asks once: the first tap turns its row (or the header's start-over button) into "Tap again to clear this conversation", and only a second tap clears it. One tap had cleared a long conversation, a return number with it, for good.
- A long message, while its answer is written, reads as text at the body's size from the start, its first eight lines, instead of a 26 pt headline over the composer; a short one's words come in within half a second.
- A rating's Send works with nothing written: the score was already taken at the tap, and the card folds into its thanks. It had been a button that did nothing.
- A key the server does not know (a 401 on the config) hides the launcher, as `app_not_live` does, and the reason stays in the log: a question had got "Unknown or revoked publishable key." in the sheet.

### Changed

- `RendelMotionScale` has the console's fifth duration, `reveal` (620 ms), and its exit curve, `exitCurve`. The SDK's own bottom sheets (preferences, conversations with the team, the team's page, leaving the app, a picker) open and close at once when the device asks for less motion; they had slid for 250 ms whatever it said.

## 0.103.0

### Security

- A link in an answer to a site that is not one of the app's own (`own_sites` on its config) opens only after the person says so: "Open another site?" names the site, with Go back and Open site (`askToLeave`). The thread declares `leave_check`, so the server sends such a link as written; an older build is sent it with the site's name beside its words.

### Fixed

- An empty checkbox or radio, an unpicked star and a switch that is off read as controls (3:1 and more): stars are outlines until picked, the off switch has a ring, and the on switch's track darkens a light brand colour until it reads.
- The header's buttons and the composer's controls are 48 to the finger, Android's least, with their glass where it was; read aloud and close in the voice capsule were 40 tall, under Apple's 44 as well.
- Under reduced motion the streaming caret and a block's loading placeholder no longer keep the app drawing frames while nothing moves.
- Support photos, a follow-up's picture, the launcher icon and the header logo are decoded at the size they are drawn: a phone's 12 MP photo took about 48 MB of memory for a 132 pt picture.

## 0.102.0

**Added**

- `RendelStrings.pictureOf` (*Picture {n} of {count}*) and
  `pictureNumber(n, count)`: a gallery picture with no `alt` and no caption
  is read by its place, in the panel's language. A lone video stays
  *Play video*.

**Fixed**

- An amount with a tone showed two signs when the model wrote its own
  (*−€-4.20*); it shows the tone's, in front.
- The primary's lit fill kept the light from above at 82% for every accent,
  so white words read under 4.5:1 on accents that pass flat (a teal at 4.42,
  a rose at 4.17). The light now gives way until a quarter of the way down
  holds 4.5:1.
- An offer's unit is drawn in the ink; on dark themes it read 4.4:1.
- A form's text row was a second, nameless button to a screen reader.
- A line, area or grouped chart named its peak over gridlines at its halves;
  it names a round top over round gridlines (0, 250, 500).

## 0.101.0

**Added**

- Five components, each offered only to a build that declares it:
  `steps` (instructions read in order, numbered on a rail, with nothing to
  tick), `offers` (the coupons a person holds, a ticket each, the code
  copied on a tap), `cart` (a basket changed in place: a stepper a line and
  a subtotal that follows; its button sends the quantities as a form
  submission for its `cart_id`), `journey` (a trip's legs, a card each, the
  wait between two on the line between them) and `gauge` (one reading on a
  half dial of named bands).

## 0.100.0

**Changed**

- Human support's "I'm sorted" no longer looks like a message: it is the
  message card's first row, a question (`supportSortedAsk`, *Got what you
  needed?*) answered by a small button in the app's colour. Before the team
  has written, the row asks `supportMistakeAsk` (*By mistake?*) beside
  `supportBack`. While the box steps aside for an email address, the row
  stands on its own above it.

**Deprecated**

- `RendelStrings.supportMistake` is no longer drawn; it stays so an app that
  sets it still builds.

## 0.99.1

**Changed**

- Rendel's own launcher is pictured too, not only one drawn with
  `RendelLauncher(builder:)`: its PNG and where the app placed it go to
  `POST /v1/apps/launcher-snapshot` the same way, once a run and only when it
  changed. Every app places `RendelLauncher` somewhere of its own, and the
  console's **Appearance › Launcher** now draws Rendel's button there, in the
  look being edited. Nothing changes on screen.

## 0.99.0

**Added**

- **A picture of the app's own launcher, for Appearance.** A launcher drawn
  with `RendelLauncher(builder:)` is pictured once it has settled (1.5 s
  after it is first drawn), and the PNG and where it sits, in logical points,
  go to `POST /v1/apps/launcher-snapshot`, once a run and only when it changed
  since this device last sent it. The console's **Appearance › Launcher**
  then shows your button where your app draws it, instead of Rendel's.
  Nothing changes on screen.
- **A note from the app's team, as the assistant opens.** When the app's team
  (or Rendel's staff) blocks or warns a person in the console, Rendel asks
  `GET /v1/standing` as it opens. A block shows the team's words (or a calm
  sentence in the person's language) over the composer and rests it until
  the block lapses; a warning shows once, over the composer, with a ✕, and
  the assistant answers as usual. Earlier builds still see a block when they
  next ask, in the same words. New string: `RendelStrings.dismissNotice`.

## 0.98.1

**Fixed**

- The email step of a conversation with the team says "email address" where
  it said "address": `supportContactChange` ("Change the email address"),
  `supportContactTooMany` and `supportContactTest`, in all six languages.

## 0.98.0

**Added**

- Under the box for the emailed code in a conversation with the team, a
  person can ask for the code again or change a mistyped address: the code
  card has "Send the code again" and "Change the address". A new code makes
  the earlier one stop working; the server sends at most two an hour and takes
  three changes of address in a conversation. Six new `RendelStrings` fields
  carry the words: `supportCodeResend`, `supportCodeResent`,
  `supportCodeLater`, `supportContactChange`, `supportContactTooMany` and
  `supportContactTest`.

**Fixed**

- On a test key, which emails nobody, the card no longer asks for a code that
  is not coming: it says the address is saved and that no email is sent.
- "Thanks. Check your inbox" is said only when an email went.
- A conversation with the team names the day where it runs into another one
  ("Wed, Nov 12"), as the web SDK does. Lines from different days stood under
  each other with only their times and read as one message sent twice.

## 0.97.1

**Fixed**

- Once the app switches Support back on, a page or app that saw it switched
  off picks that up when the person comes back to it, when Rendel or
  `openSupport` opens, or within five minutes, without a restart.
- After "By mistake? Back to the assistant", `openSupport` opens a fresh page
  and the next message starts a new conversation.

## 0.97.0

**Changed**

- `Rendel.openSupport(context)` opens the team's page at once and no longer
  waits on the network. The conversation is created by the person's first
  message, so opening and leaving puts nothing in the team's queue.
- A conversation closed because the app switched Support off shows the
  closing line and the app's contact channels as rows to tap, with no
  message box.
- While the team is answering (a reply in the last half hour, or the person
  on the page), someone without notifications keeps writing and the email
  request sits above the box. Once they leave or the team is away, the
  email is asked for first.
- The time the team is back shows on the person's clock, in their language,
  on the page and in Recent.
- A read the team asks for reaches the person from the unread check, not
  only while the support page is open; an ask-first read goes away when it
  runs out, and the buttons say Allow and Not now.
- A support card runs when the person taps yes, sends what they typed for a
  card that asks for it, and keeps the card open when the words don't match.
- While Support is off, `openSupport` opens only the person's own
  conversation, to read why it closed and how to reach the team; it starts
  none.
- When too many conversations were started from one place, the page says so
  over the box and keeps the line to send later.
- Every Support request carries `X-Rendel-SDK`, and "By mistake? Back to the
  assistant" tells the server, so that conversation leaves Recent.
- A support page that is open when the app switches Support off shows the
  closing line and the channels at once; a line sent then says it no longer
  reaches the team. The channel buttons read "Call …" and "Email …".
- A support card whose action failed reads "Didn't go through" every time the
  conversation is opened again, never "Confirmed".
- A failed unread check no longer stops the checks that follow; a reply the
  person writes is limited to 4,000 characters, and a line that didn't send
  keeps its words.

## 0.96.1

**Changed**

- The messages waiting at the top of the thread and the row for an open
  conversation with the team belong to the opening: a question sent puts
  them away, and a new conversation brings them back. They also step aside
  while the keyboard is up.

## 0.96.0

**Changed**

- The composer leads with the place to type by default: a "+", the place
  to type, and the microphone as a round button after it.
  `RendelConfig.voiceFirst` now defaults to `false`; set it to `true`, or
  choose Voice first in the console's Appearance, for the wide microphone in
  the middle with a keyboard beside it.
- Suggestions with no picture are a list under the greeting: one glass
  card, a row for each with its title over its line and a round arrow at
  the end. With pictures (`RendelLook.suggestionCards`) they stay the row of
  cards over the composer.

## 0.95.1

**Changed**

- A suggestion with no picture from your app (`RendelLook.suggestionCards`)
  is drawn with its words alone: the square with a sparkle that stood in its
  place is gone.

## 0.95.0

**Changed**

- The composer leads with the microphone again (`RendelConfig.voiceFirst`,
  true by default): at rest a glass "+", the microphone wide in the middle,
  held to speak, and a glass keyboard that opens the box. With `voiceFirst:
  false`, or Typing first in the console's Appearance, the place to type leads
  and the microphone is a circle after it. Both are drawn in the panel's
  glass, with no outlines; the box lays Photos, Camera and Files out under the
  words again, beside a round send.
- Voice mode rises more slowly (0.65 s) and the held microphone swells an
  eighth, easing out. Typing first, the microphone swells where it is and the
  frosted circle grows from it; the heard words show once it is under them.
- Pressing the microphone puts away a keyboard left up from typing.

**Added**

- `RendelConfig.voiceFirst`, and the published `copilot.voiceFirst` the
  console's Appearance writes.

## 0.94.0

**Added**

- A confirmation card draws a file parameter's photos (`params_display[].images`)
  in its row, at the card's row picture size, instead of the file's name. The
  build declares `card_pictures`; without it the server puts the first photo
  beside the card's question.

## 0.93.0

**Changed**

- The panel has a new look, in light and dark themes: frosted glass controls,
  a soft light behind the panel in your app's colours, a round menu button at
  the top left, read aloud and close in one capsule at the top right, a centred
  opening, suggestions as cards, and an 80-point message card. The + opens its
  sources over the message card, so nothing on the page moves. Start a new
  conversation and the page steps are in the menu. Everything the panel did
  before still works: your assistant's name and logo, the test-mode badge, the
  send, attach and voice glyphs you chose, an answer's first action lit
  beside the +, links in the opening's subtitle, your team's recent
  conversations, your arrows and card style, and every text size. Nothing to
  change in your code.

**Added**

- `RendelLook.groundLight`: the two colours of the light behind the panel,
  left then right, drawn as pale pastels. Unset, both are your theme's
  accent.
- `RendelLook.suggestionCards` (`RendelSuggestionCard`): a short title, the
  line under it and an image (an asset path or an https URL) for a
  suggestion, keyed by its text. A suggestion without one is drawn with its
  own words. The same names as the web SDK's `groundLight` and
  `suggestionCards`.
- The string `menu`, the menu button's label, in all six languages.

## 0.92.4

**Fixed**

- An `identify` that does not land on a busy server (408, 429, 5xx) or a
  dropped network is tried again after 2 s, 10 s, 30 s and 2 min, while the
  same person is signed in. Before, one failed call lost the person's traits
  for good, and the console showed them by their id. A refusal (a `userHmac`
  that does not match, an id that is no id, a key the server does not know)
  is not tried again: it is logged once as `identify_refused` with the
  server's code and message. A sign-in still waits for the first try only.
- A product card's title on a rail keeps its words whole at large text
  sizes: when its widest word would not fit the card's line, the title is
  drawn only as much smaller as that word needs, and never below its size at
  1.0. Before, Flutter broke the word across two lines ("Ke / bapçısı" at the
  largest accessibility text).

## 0.92.3

**Fixed**

- When Rendel's server no longer knows the actions this build registered
  (`manifest_unknown`), the SDK sends them again and tries the turn once
  more by itself. Before, every turn failed with "close and reopen the app"
  until the SDK sent its actions again, at most once a day, since it
  remembered having sent them.

## 0.92.2

**Fixed**

- The Turkish line shown while an action runs reads whole in its pill on
  a phone: 0.92.1's "Uygulamanız kontrol ediliyor…" was cut to "…ediliy…"
  on a 402-pt iPhone. It now says "Uygulamaya bakılıyor…".
- The French status lines fit the pill too ("Vérification de l'app…",
  "Lecture des détails…", where they ran to 28 and 25 characters), and the
  German, French and Spanish lines now read the same in the mobile and
  web SDKs.

## 0.92.1

**Changed**

- A launcher whose label neither the code nor the console wrote says the
  SDK's own word in the language the assistant answers in, as the web SDK
  does: "Sor" in a Turkish-only app, where it said "Ask".
  `RendelStrings.launcher` holds the word, in every language the SDK ships.

**Fixed**

- A card's short facts ("25-35 dk", "Min. 150 ₺") are no longer cut
  mid-word at its edge: a fact that does not fit whole is left off, with
  the ones after it, and a single one wider than the card ends in an
  ellipsis.
- In Turkish, the SDK's own words say "siz", as the assistant does by
  default, where "Checking your app…" and "Thanks for telling us" said
  "sen"; "Listen to this answer" says "yanıt", not "cevap".

## 0.92.0

**Changed**

- Without a `locale`, on a phone whose language your assistant does not
  answer in, the SDK's own words are English only when the assistant
  answers in English, else in its first language: a Turkish-only assistant
  on a German phone opens in Turkish, as its welcome does (0.91.0 opened it
  in English).

## 0.91.0

**Changed**

- The person's question over an answer is 12pt in the soft ink instead of
  12.5pt in the faint one, so it reads at a glance. It stays on one line.
- Without a `locale`, the SDK's own words follow the phone's language only
  when your assistant answers in it (`languages`, else the languages picked
  under Persona, which the app config now carries), and are English
  otherwise. A phone outside the app's `languages` used to get the first of
  them; pass your app's language as `locale` to keep its words in it.

## 0.90.0

**Changed**

- A table gives a long column name up to three lines instead of cutting it
  to one ("Whey Protein 90…").

## 0.89.0

**Changed**

- A product card with no picture, or one that does not load, draws no
  picture area instead of a blank plate.

## 0.88.1

**Fixed**

- `identify` with what a missing field becomes (`'null'`, `'undefined'`, blank)
  logs `invalid_user` and signs the person out instead of making every user
  one person, so the next person on a shared phone never opens on the last
  one's thread. `reset()` also forgets the conversation a relaunch would open
  on when no thread was open.

## 0.88.0

**Breaking**

- iOS 15 or newer. The podspecs and Swift packages of `rendel` and
  `rendel_push` said 13, below what the package builds on, so an app set to
  13 or 14 failed to build. Set `platform :ios, '15.0'` in `ios/Podfile` (and
  the Runner's deployment target) if yours is lower.

**Fixed**

- A question in another language than the app's no longer waits under "Thinking…" in the app's language: the panel's words switch as soon as the server hears the language (`turn.lang`), before the answer starts.

**Changed**

- A launch no longer posts an unchanged manifest again: the SDK remembers what it sent for the app key in the last day, and sends it again once a day.

## 0.87.0

**Added**

- `Rendel.setAnalyticsConsent(bool)`. With "Wait for the user's consent" on in
  Settings, taps and screen views wait for `true`; `false` stops them and
  drops what waits. Not kept between starts.

## 0.86.0

**Added**

- After the team closes a Support thread, the person is asked once how it
  went: a thumb, then an optional comment, in the server's words for the
  conversation's language. `RendelSupportState.rating` holds them.

## 0.85.0

**Changed**

- The composer comes first: at rest a round "+", the place to type as the
  widest thing in the row, and a round microphone after it. One tap on the
  field opens the box with the keyboard up. Beside a lit action a round
  keyboard stands in for the field.
- `theme.radius.control` reaches the composer's buttons and the microphone.
- The highlight behind a marked phrase is made from `colors.accent`.

**Added**

- `RendelFollowup.imageUrl`, drawn on the follow-up card; without one, the
  app's published logo.

**Fixed**

- A form's unchosen dropdown said "not chosen" in English in every language.

## 0.84.0

**Changed**

- Cards are raised by default, as the console's Appearance already showed
  them: a plate and a product card draw the glass with a soft shadow unless
  the published look sets `style.card` to `outlined` or `flat`. The shadow
  is about a third lighter than `raised` drew before. To keep the earlier
  look, choose **Cards › Flat** in Appearance and publish; no rebuild.
  `RendelTheme.card` defaults to `RendelCardStyle.raised`.

## 0.83.0

**Added**

- What I remember for you lists the facts the app passes with `identify`
  and the ones its backend sets (`POST /v1/people/:id/notes`) under **From
  the app**, and notes Rendel kept without a label under **Other**, each
  with Forget. New string `memoryOther`.
- `currentTextFor` gains an optional `{bool asked}`: a confirmation card
  whose action has **Show the lines that change** on asks the app for the
  current text and marks what changes. Existing implementations keep
  compiling.

**Changed**

- Support's "Want the reply by email too?" card shows only when the server
  says the app emails people who can't get a notification
  (`contact.offer`).

## 0.82.0

**Added**

- Pairing with the console from the message box. On a test key, the code
  the console's Test page shows (`K7Q2-M9XD`) sent as a message pairs the
  device instead of being asked, and a line over the composer says until
  when, or that the code did not work. No pairing screen of your own and
  no rebuild. Live keys send it as any other message. `Rendel.pair` is
  unchanged, for a pairing screen of your own. New strings `paired` and
  `pairFailed`.

**Fixed**

- A question typed while the answer before it was still being written went
  nowhere. The box a question was typed in now stays while the answer is
  written: it says what the turn is doing, Send turns until the answer is
  done, and what is typed meanwhile is kept for it. The keyboard still goes
  on Send, so the page has the screen; the empty box goes back to rest
  once the answer is done, as before.

## 0.81.1

**Fixed**

- A button turning enabled (a confirmation card's, once a required quantity
  is stepped up from 0) blends into its colour and darkens its shadow in
  place, and back. It drew a dark smudge with no fill for a frame, then
  jumped to the accent.

## 0.81.0

**Added**

- `RendelLauncher(builder:)`: the launcher as your own widget. Return the
  visual only; Rendel makes it pressable and spoken, puts its count or dot
  on the corner, steps it aside for the bubble, shows a waiting message
  over it and drags it. `RendelLauncherStatus` carries the label, the
  team's unread count and what waits. The SDK tells the console which
  launcher the app draws, so Appearance says when its launcher look does
  not apply.

## 0.80.0

**Added**

- `RendelConfig.launcherLight`: a light over the launcher's fill and under
  its icon, inside its ring, published as a colour strongest at a point
  with its strength and reach. Drawn as given; Appearance warns when the
  icon is hard to read under it.
- `launcherIconSize` (12–48) and `launcherGlowStrength` (0.1–1).

## 0.79.0

**Added**

- The launcher's own look, each optional and publishable from Appearance:
  `RendelConfig.launcherFill` (a `Gradient` in place of the accent, drawn
  where the icon or word reads on it), `launcherRing` and
  `launcherRingWidth`, `launcherGlow`, and the round launcher's
  `launcherSize` (40–72; its icon grows with it).

## 0.78.1

**Fixed**

- A confirm card the team sent shows its answer as soon as it is given on
  this phone: a reload reads only the lines after it, so the card kept its
  buttons. Its line also keeps its pictures and files when its card opens.

## 0.78.0

**Added**

- A ✕ on the optional email card ("Want the reply by email too?") puts it
  away for that conversation, kept on the phone across opens; the required
  one stays. Its spoken label is `RendelStrings.supportContactSkip`.

## 0.77.3

**Fixed**

- A confirm card the team sent that the server will not open on this phone
  (the conversation was sorted first) shows as not answered, not loading,
  and is asked for once (Web 0.53.4 does the same).

## 0.77.2

**Changed**

- The way back (‹) on the team's page opens Rendel's page when the team's
  page came first (the launcher, the reply banner, a push, the app's own
  "Contact us"), as on the web; it used to leave the person in the app.

## 0.77.1

**Changed**

- ✕ on the team's page closes all of Rendel, as on the web: one tap takes
  the person back to the app. The way back (‹) still returns to Rendel's
  page.

## 0.77.0

**Added**

- Recent on Rendel's start: under the suggestions, the person's last three
  sorted conversations with the app's team (the open one keeps its row at
  the top), and See all, which opens every one by week with a search. A
  sorted one opens as it was, under "Sorted on Oct 28", and its box says a
  line opens it again; writing in it opens it again in place, under
  "Opened again" (Web 0.53.0 draws the same).
- The team's reply while the person is in the app: a banner across the top
  while Rendel is closed (from `RendelLauncher`, which checks every half
  minute while a conversation is open), a line at the top of an answer while
  it is open; nothing jumps. The page opens at "New" above the lines they
  had not read, from the banner, the row or a push.
- The row back in Rendel says "Waiting for the team · back tomorrow at
  09:00" with a clock while the team is away.
- `Rendel.supportStatus` (`open`, `unread`) for a dot on your own Ask
  button; `Rendel.openSupport(context, thread:)` opens one of the person's
  conversations; a push from the team opens its own thread.

## 0.76.1

**Fixed**

- On the page with the team, Save on a wrong address keeps the field and its
  keyboard, and the warning under the field now stays above the keyboard
  instead of under it (Web 0.52.1 does the same).

## 0.76.0

**Changed**

- The page where a person writes to the app's team is drawn as a messaging
  app people already know (Web 0.52.0 draws the same). A back control to the
  assistant, the team with who is helping and when they answer ("Dana is
  here · replies in about 10 minutes" in green, "Back tomorrow at 09:00" in
  amber), and a close, or a tick once the conversation is sorted. The
  person's bubbles sit at the end in the app's accent with "Read" under the
  newest run the team has read; the team's are white under "Dana · Halden
  team" with the avatar at the run's foot; what happened is small in the
  middle with its time; pictures show as pictures. While the team is away,
  its auto-reply and the email ask sit in the team's column; a card the team
  prepared says who prepared it; sorted is a card at the end and the box to
  write in stays. "I'm sorted" is a chip above a white pill composer whose
  hint names the team.

**Added**

- `RendelSupportState.presence` and `teamReadSeq`, and the entry's
  `pictures` and `markerKind`. New strings `supportRead`,
  `supportSortedTitle`, `supportSortedBody` and `supportPreparedBy` in every
  language; `supportWriteTeam` reads "Message the {team} team" in English.
  `showRendelSupport` takes the assistant's name for the way back.

## 0.75.1

**Fixed**

- An address that is not one, such as "ahmet", is said under the email
  field when the person leaves it or taps Save, by the rule the API checks
  it with, and nothing is sent until it is right; a saved address says so
  in the card. Before, the field took anything, and the API's refusal
  showed the placeholder "you@example.com" as a line of its own under the
  card. New strings `supportContactEmpty` and `supportContactInvalid` in
  every language.

**Changed**

- The support page's "Want the reply by email too?" card and its note on
  when the team is back are drawn in the panel's own look instead of as
  grey boxes: the card is raised, with its own mark, and its field and Save
  are one control; the note sits quietly on the team's side. The
  conversation is drawn on the panel's own ground, with the team's lines
  raised on it.

## 0.75.0

**Changed**

- The page where a person writes to the app's team reads like a messaging
  app, as on the web (Web 0.51.0). The person's lines sit at the end of the
  page in the app's accent, the team's at the start under the name and
  initial of whoever answered, and one speaker's lines within five minutes
  read as one run with the time under it. A line on its way says
  "Sending…", one that did not go is outlined with a way to send it again,
  the team typing shows three dots, and when the team is away the card says
  when they are back. "I'm sorted" (or "Back to the assistant", before the
  team has written) is a button in the header instead of a link at the
  bottom, and the box to write in always names the team. Photos and files
  are behind one paperclip. The person still never sees whether the team
  has read their line; only the team sees that.

**Added**

- A conversation with the team that is not sorted no longer disappears when
  its page closes: while it is open, the top of the thread shows "Your
  conversation with the {team} team" with the newest line and the team's
  unread count, and a tap opens it again. It is there after the app is
  relaunched, because the thread is read from the server, so an app that
  opens Rendel from its own button (`Rendel.open`) finds it too. The count
  is read when the thread opens and every minute while that conversation is
  open. New strings `supportRowTitle` and `supportSending` in every
  language; `ThreadScreen` takes `support`, `supportTeam` and
  `onSupportOpen`.

## 0.74.0

**Changed**

- On iOS, `add_to_calendar` opens the event in the system's own "Add to
  Calendar" sheet, by way of a calendar file from the API in the in-app
  browser, instead of Apple's event editor. The package links no EventKit any
  more, so App Store Connect no longer asks your app for
  `NSCalendarsUsageDescription`: it scans the binary rather than running it,
  and refused a build over that line on 2026-11-02 although the editor had
  needed no permission since iOS 17. An app that added the line for an
  earlier release can remove it. The button now works before iOS 17 too,
  where the editor used to open nothing. Android is unchanged.

## 0.73.4

**Fixed**

- A turn that hands the person to the app's team no longer ends as "No
  answer came back. Try again." under the thread once the support page
  closes: the handoff is the answer, as the web SDK already treated it.
- The support page sits on the keyboard: its place to write was drawn
  under it on Android, so the person could not see what they typed.
- A person the team cannot reach any other way writes their first line
  before the email box: the box hid the field from the start, though the
  server takes one line and asks for the email after it.

## 0.73.3

**Added**

- After a thumb down, a "Talk to the team" button under that answer opens
  the support page, where the app turned on "After someone rates an answer
  down" in Support's settings. The server says when; the label is
  `RendelStrings.supportOfferTeam`, in the six shipped languages.

## 0.73.2

**Fixed**

- A thread reopened from a push, after a relaunch or from a follow-up shows
  Rendel's own words (a confirmation's "This cannot be undone" and "Go back")
  in its answers' language, as it did live, not in the device's. It takes each
  answer's `lang` from the conversation's history.
- "Your answer is ready" goes once the thread shows the conversation it is
  about: its card no longer sits at the top of that very answer, and its popup
  no longer comes back over the launcher. Opening Rendel read its cards in the
  same moment it went back to the conversation, so the card stayed.

## 0.73.1

**Added**

- Human support, ready to turn on from the console: `Rendel.openSupport`,
  `Rendel.supportUnread` and `Rendel.supportOpen`. When someone asks for a
  person, a panel opens with your team; lines arrive live, cards your team
  sends draw as Rendel's own, and a push brings the person back to the thread.
- A person can send a photo or a PDF to the team.
- The launcher goes back to an open conversation with the team, and stays for
  it while the assistant is paused.

**Fixed**

- Photos picked from the library are scaled to at most 2048 px, and an
  iPhone's HEIC reaches the server as a JPEG.

`rendel_push` 0.3.0 comes with this tag: a reply on the thread on screen makes
no banner, and Android keeps one notification per conversation.

## 0.73.0

**Added**

- A confirmation's yes carries the signed-in person and their token, so a
  write the server makes as them runs at the tap and is done even if the app
  is closed right after. The conversation says so when they come back.
- Rendel tells the server when the person leaves the conversation (the sheet
  closes, or the app goes to the background with it open) and comes back, so
  "Your answer is ready" reaches someone who closed the sheet, and comes
  sooner once they are gone.
- A dot on `RendelLauncher` while the sheet is closed and an answer finished
  unseen, or a confirmation card waits for the person, said to screen
  readers. `Rendel.waiting` (`RendelWaiting.none`, `answer`, `approval`)
  lets a button of your own show the same.
- `RendelStrings.chooseOption`, `readMore`, `answerWaiting` and
  `approvalWaiting`, in the six languages.
- Includes the code for support with your team; it stays off until the console turns it on.

**Fixed**

- An answer whose stream was cut is asked for every 2 seconds, up to a
  minute, and again when the app comes back to the front, instead of once
  when the sheet opens.
- A list field's placeholder and an article card's button without a label
  were English in every language.
- A filled button turning disabled (a form sending, say), or a chosen chip
  let go, no longer throws "A borderRadius can only be given on borders with
  uniform colors" in debug on every frame of the 180 ms change, which left the
  control blank meanwhile. Release builds never asserted, and the lit fill
  looks exactly as before.

## 0.72.2

**Fixed**

- `RendelLauncher` no longer hides itself and comes back a minute later. It
  went away while Rendel's API could not be reached (a slow or failed config
  fetch) and while new conversations were paused for your organization; now
  it stays. A question asked while paused is answered with a calm notice, one
  asked during an outage fails with a retry. `Rendel.available` still says
  when either is the case. Only `enabled: false`, the console's switch, a
  suspended app and a live key before Go live hide it.

## 0.72.1

**Fixed**

- With `launcherDraggable` on, the launcher shows on the screens that place
  `RendelLauncher`, as it does undragged. A home screen's placement kept it
  over every screen pushed above it, so it could not be taken off one.

## 0.72.0

**Fixed**

- `Rendel.reset()` tells the server the person signed out
  (`POST /v1/identify/reset`). The device id outlives a logout, and the
  server kept the device bound to them, so the next person on the phone was
  served their follow-ups, inbox and push.
- `Rendel.identify` with a different user drops the last person's
  follow-ups, as `reset` does.

## 0.71.0

Not published as a tag; use 0.72.0, which includes it.


**Added**

- `Rendel.changes`: a stream of `RendelChange`, one for every write the
  server carried out on your API for the signed-in person (a confirmed card,
  or a card-less write with an Undo), and one more with `undone` true when
  they take it back. It carries the action's name and the values the call was
  made with, so a screen that read its data at launch, such as a favourites
  list, can reload it instead of showing the old state until the next launch.

## 0.70.1

**Fixed**

- At the largest text sizes the line a write without a card leaves in the
  answer puts its Undo under the words. Beside them, on a small phone, the
  words were broken a few letters a line.

## 0.70.0

**Added**

- A relaunch opens on the last answer. When the app is opened again within an
  hour of the last question, for the same person (or the same signed-out
  device), the thread comes back with that answer, one that finished while the
  app was closed included. Another person, Start over, signing out or an older
  turn open a fresh thread.
- Every turn sends the device's UTC offset (`client.utc_offset_minutes`), so
  "today" and "tomorrow" in an answer are the person's own.

**Fixed**

- At the largest text sizes the launcher's word and the welcome heading grow
  to a point (1.5× and 1.6×) instead of breaking their layout.
- The danger button's words are readable on dark themes: they are white where
  white reaches 4.5:1 on the colour and dark where it does not
  (`RendelTheme.onDanger`). A map in a dark theme uses a dark map style.
- On a 375pt phone, month labels under a chart's bars drop a year they all
  share, and the pinned names of a comparison wrap to two lines instead of
  being cut.
- A value a confirmation card waits for reads "Label · Required" until it is
  filled, and its empty field shows the same "…" as the card's sentence.
- A second tap on Send within 600 ms, before the answer starts, lands on
  nothing instead of on whatever moved under the finger.
- A paragraph taken out of the thread before it animated no longer reports an
  error while it is disposed.

## 0.69.3

**Fixed**

- A confirmation card with a number field draws. The field had no width of its
  own in its row, its layout failed, and the answer page was blank when the
  card was alone on it, or the card was missing beside other blocks; the
  thread then stopped drawing later answers until the app restarted.

## 0.69.2

**Fixed**

- A message waiting as a card at the top of the thread no longer covers the
  answer: the page starts below the cards. Its title was drawn in the accent's
  ink, white on the light card; it is in the surface's ink now.
- A dragged launcher stays above the app's bottom bar: the slot the app placed
  it in (a `floatingActionButton` sits above a `bottomNavigationBar`) is the
  lowest it settles. A slot near the top limits nothing.
- Each answer page keeps the language it was answered in: stepping back to an
  English page after a Turkish turn draws it with the English words.
- Map pins of places close together no longer draw their labels over each
  other: one that would gives way to a dot, still named for a screen reader,
  and full screen a tap on it opens its callout.

## 0.69.1

**Fixed**

- An app on current Flutter and Android Gradle builds without forcing a
  `compileSdk` on Rendel's plugins. Reading aloud streamed through
  `flutter_pcm_sound`, which builds against Android 33 and fails Flutter
  3.44's AAR check (its embedding needs 34). Its Android and iOS code (public
  domain) now live in Rendel's own plugin and build with the app's
  `flutter.compileSdkVersion`; the dependency is gone. The voice sounds as
  before. An app that uses `flutter_pcm_sound` itself keeps it: Rendel's copy
  has a channel of its own.
- `Rendel.setPushToken` takes `androidPackage`, and `rendel_push` 0.2.1 sends
  it with an Android token, so Settings › Channels can say when the app is not
  in the Firebase project yet.

## 0.69.0

**Added**

- A write that can be taken back runs without a confirmation card, and the
  answer offers Undo instead (Tuna 2026-10-29: "sepete eklemek destructive
  değil, onay kartına gerek yok; gerekirse kolayca geri alabilmeli"). An
  action names its inverse (`undo`, e.g. add to cart ↔ remove from cart) and
  then does not ask (`confirm`, `RendelUndo` / `RendelConfirm` in code); the
  answer opens with a line ("Added … to your cart · Undo") that runs the
  inverse once, for ten minutes. Destructive actions and writes without an
  inverse still ask. The SDK declares the `action_done` block; older builds
  keep the card.

## 0.68.0

**Added**

- Push straight to Apple (design/plans/push-channels.md, Tuna 2026-10-29):
  `Rendel.setPushToken(token, apns: RendelApnsToken(...))` says a token is an
  iOS device token, with its build's environment (`sandbox` for a debug
  build), bundle id and Team ID. Rendel sends it with the app's .p8 key, so
  an iOS app needs no Firebase. A token without `apns` is a Firebase token,
  as before.
- `Rendel.pushFirebaseOptions(androidPackage)`: the Firebase options Rendel
  read from the app's service account, for `rendel_push` to start Firebase
  with on an Android app that has none of its own.
- `rendel_push` 0.2.0, at the same tag, is native on both platforms: iOS
  asks Apple for the token itself (no Firebase), Android calls
  firebase-messaging from Gradle with a version range (no Dart-side pin, no
  `google-services.json` needed). See its CHANGELOG.
## 0.67.1

**Fixed**

- An answer survives the sheet being closed before it arrived (Grove,
  2026-10-29). The turn always went on, but its page was made only by the
  open screen, so reopening showed the previous answer with the question
  gone. Reopening now catches up: an answer that finished while closed is
  the newest page, one still coming shows its question. A turn whose stream
  was cut (the connection dropped, the answer stalled) is recovered from the
  server when the sheet opens, if the server finished it.

**Added**

- Values set on the confirmation card (`card_fill`, sent with every chat
  request). An editable value the server leaves for the person (`required`
  on the control, absent from the parameters) is drawn empty, and the
  confirm button waits until it is set. The server then lets the assistant
  propose a card without asking for such values one turn at a time: a
  return now goes order, item, card, with the reason and the refund chosen
  on the card.

## 0.67.0

**Changed**

- The thread's own words follow the language the conversation is answered
  in (Tuna 2026-10-29). A Turkish question in an app set to English
  (`languages: ['en']`) was answered in Turkish under "Thinking…", "Go
  back", "This cannot be undone" and "Arrives in about 10 min". The server
  now names the answer's language on `turn.start` (`lang`), and the thread
  draws its status line, cards, composer and controls in that language when
  the SDK ships it (en, tr, de, fr, es, ar), and in `RendelConfig`'s
  otherwise. A new conversation starts in the config's language again.
  `RendelConfig.strings` still wins whole, and what the SDK sends and speaks
  (`locale`, `languages`, dictation, read-aloud) is unchanged. The launcher
  and the follow-up card, outside the thread, keep the config's language.

## 0.66.0

**Added**

- The launcher's look and place, chosen in the console's Appearance (Tuna
  2026-10-28), or in code on `RendelConfig`:
  - `launcherStyle`: `RendelLauncherStyle.label` (the icon and the word, the
    default) or `RendelLauncherStyle.icon`, a round button with the icon
    alone, as tall as the labelled one, which still says the word to a
    screen reader;
  - `launcherIcon`: one of 20 icons by name (Phosphor, fill weight;
    `sparkle` by default), or `custom`, the customer's own icon uploaded in
    the console, fetched like the logo (`/v1/apps/launcher-icon`) and drawn
    in the launcher's ink. A name this build does not carry, and an icon of
    their own that has not loaded or cannot be, is the sparkle;
  - `launcherDraggable`: people may drag the launcher. It then draws itself
    once, over the app, wherever the first `RendelLauncher` was placed, and
    every placement keeps an empty slot. Let go, it settles 20 from the
    nearer side at the height it was let go, inside the safe area, and keeps
    that place on every screen and after a restart, on that device. A press
    that moves less than 6 points is still a tap. The "In the app" popup
    opens over it from the side it is on.
- `path_parsing` (pure Dart) as a dependency, to draw the icons.

**Changed**

- The launcher leads with an icon before its word, 20 square and 8 from it,
  as the web SDK's and the console's preview do, with the web's 16 before
  the icon and 20 after the word.

## 0.65.2

**Fixed**

- A microphone pressed and let go at once would not press again for about
  30 seconds (Tuna 2026-10-28, Grove). Let go while the recogniser was still
  starting, the stop went nowhere: the session opened anyway and held the
  microphone, and the thread, until its pause ran out. A stop that arrives
  while the recogniser starts now ends the dictation there, and the
  microphone is never opened.

## 0.65.1

**Fixed**

- The opening screen matches the console's Appearance preview (Tuna
  2026-10-28, Grove on a phone beside the preview):
  - the welcome opens at the top of the panel, where the conversation will
    be, instead of mid-screen;
  - the suggestions card is the raised surface (`surfaceRaised`), as on the
    web, instead of the grey `surfaceHigh`;
  - every text style names its letter spacing, so a Material 3 host's text
    theme (0.25–0.5) no longer spaces the panel's words wider.

## 0.65.0

**Changed**

- An answer flows in at one pace, as Monogram's does (Özlem 2026-10-28: ours
  came "tak tak tak", a paragraph at a time, each in a burst of its own).
  The page has one writer: its words come in at 110 characters a second, a
  long paragraph faster so none takes over four seconds, and each paragraph,
  card and section enters once the words above it are written, top to
  bottom. A `==marked==` phrase is no brighter than its words. A text that
  streams in keeps the same pace as more arrives, with the caret held back
  until the words so far are in. Under reduced motion everything is simply
  there, as before.

## 0.64.1

**Fixed**

- A voice whose stream fell behind was heard as a crackle (Özlem 2026-10-28:
  a 288 ms hole mid-word on a recording): the speaker ran dry and was then
  fed a tenth of a second at a time, stopping and starting on each. Once the
  speaker runs dry the voice gathers half a second again before going on, as
  it did to begin, so a stall is one pause.

## 0.64.0

**Fixed**

- An answer's `**bold**` arrived as its asterisks (Özlem 2026-10-28: the
  Cilt365 lede read "**Dehidrate Yağlı Cilt**", in every app). A text block
  now reads its inline marks as the web SDK and the console do: `**bold**`,
  `*italic*`, `` `code` ``, `~~struck~~` and `[words](https://…)`, which
  opens where its words are tapped, beside the `==phrase==` mark it already
  drew. The words arrive one after another in their own style, and a pair
  left unclosed stays as written.

## 0.63.5

**Fixed**

- The first answer's voice was cut after one breath (Özlem 2026-10-28). The
  three-second clock for the first sound ran from the request to the first
  feed, and the first answer after a cold start had half a second of its
  voice in at 2.8 s, opened the speaker past 3, and was cut. The clock now
  waits for the first bytes, and for each piece until the first sound, three
  seconds from the last; once the speaker is open nothing is cut.
- The audio session is taken after the speaker opens, not before: the PCM
  plugin sets a bare playback category of its own on opening, which took the
  spoken-audio mode and the ducking of other sound with it. Playback is named
  to the plugin outright.

## 0.63.4

- The pill behind back and forward hugs them, 72 wide: each step is 36
  across (44 high), its glyph 4 toward the other, still 28 apart (Özlem
  2026-10-27).

## 0.63.3

- Back and forward 28 apart: each glyph sits 8 toward the other while
  each step stays 44 to the finger (Özlem 2026-10-27: 36 was still too
  far).

## 0.63.2

- Back and forward 36 apart, as the console draws them: each glyph sits
  4 toward the other while each step stays 44 to the finger (Özlem
  2026-10-27).

## 0.63.1

- Back and forward are drawn in the thin line of start over and close, at
  start over's 20, instead of Material's heavier arrows, in the family
  `theme.style.arrows` names; their pill is 38 high, as the capsule across
  the header is (Özlem 2026-10-27).

## 0.63.0

- Taps are counted on their own: a global pointer route sees each tap
  without joining the gesture arena, and after the frame finds the control
  (Semantics, the nearest button, tab, field or list row), its caption for
  buttons, links and tabs (masked; never a field's text; never a list
  row's text) and a locator. Under 0.2 ms on the route per tap.
- `Rendel.track(name, [props])` sends any event with up to 20 flat
  properties; `Rendel.register` / `Rendel.unregister` set properties for
  the session; `Rendel.setAnalyticsEnabled(false)` stops screen views, taps,
  events, sessions and purchases on the device.
- Sessions: a new one after 30 minutes idle or in the background, and when
  the signed-in person changes. Every item carries it.
- `RendelName`, `RendelMask` and `RendelIgnore` widgets steer what a tap
  records. Rendel's own sheet is never recorded.
- A goal is an event name you mark in the console; the old `goal` kind is
  no longer sent.
- The iOS privacy manifest adds Other Usage Data (linked, not tracking).

## 0.62.2

- Back and forward are 24-point arrows in a 40-point pill again, as before
  0.61.0 (were 20 in 38).

## 0.62.1

- The iOS privacy manifest declares everything the SDK sends: Other User
  Content and Customer Support (the conversation and form values), Photos
  or Videos (an attached photo), User ID (`identify`), Device ID (the
  install id and the push token), Product Interaction and Purchase
  History. All linked to the user, none used for tracking. No audio: speech
  is recognised by the phone's own recogniser. Check your App Store privacy
  answers.

## 0.62.0

- `Rendel.navigatorObserver`: add it to `MaterialApp.navigatorObservers`,
  `CupertinoApp.navigatorObservers` or GoRouter's `observers:` and each
  page the app shows is counted by its route name (ids in a path become
  `:id`), on every device, whether or not Rendel is opened. Views are sent
  in batches every 15 s and when the app goes to the background.
- `Rendel.setScreen(name)` names the current page yourself; the name stays
  with that page. Each turn sends the current screen as
  `context.current_screen`.
- `Rendel.track(name, [props])`: any name other than `purchase` is a goal,
  with an optional `value` and `currency`. `props` is optional now.
- The iOS privacy manifest declares Product Interaction and Purchase
  History, linked to the user, not used for tracking. Check your App Store
  privacy answers.
- New log codes `invalid_goal` and `invalid_screen`; `unknown_event` is gone.

## 0.61.1

- The message box is written at the theme's body size (`type.body`), as
  the web's is, instead of the thread's heading size: the size an app's own
  fields use. Its family is unchanged: the console's `fontFamily`, else
  `RendelConfig.fontFamily`, else the host theme's.

## 0.61.0

- The header's Voice replies, start over and close sit in one glass capsule,
  a hairline between each. Voice replies is always the switch with a speaker
  on its knob; its word is its semantic label, no longer drawn beside it, and
  the header no longer measures whether it fits.
- Back and forward are 20 points in a 38-point pill (were 24 in 40); reset
  and close are drawn in `onSurface` instead of the soft and faint greys.
- The assistant's name is the heading at weight 500, and the header has 24
  points above it (was 16).

## 0.60.3

- Nothing is drawn around the microphone: no ring of the composer's ground
  and no drop shadow, at rest or held.
- The header's reset and close are drawn in a thin line, 20 and 22 points,
  as the console's Appearance phone shows them, instead of Material's
  heavier rounded glyphs at the display size.

## 0.60.2

- The held microphone swells once. When the recogniser opened and
  "Listening…" appeared, the pill was rebuilt and its swell played again, so
  its ring flashed a second time under the finger.

## 0.60.1

- Voice mode looks as Monogram's does, measured from its recording frame by
  frame. Pressed, the microphone's ring goes as the pill swells a fifth into
  its room, in its own colour, with no fade. The page greys a fifth darker
  (in 0.60.0 the veil was not drawn at all). The sphere is 1.7 times the
  screen's width, translucent, a little brighter toward its edge and soft
  over its last twenty points; its crown is at 55% of the screen a third of
  a second after the press and 47% by the end of the first second. Let go
  with words, it swells once while the pill thinks and fades where it is as
  the question is sent; with none, it falls away.

## 0.60.0

- The microphone is held to speak, as on Monogram. Pressed, the "+" and the
  keyboard step aside, the microphone grows and greys, the page dims and a
  frosted sphere rises from under the microphone, blurring what it covers;
  the words are written over it as they are heard. Let go, the question is
  sent: the pill says "Thinking…" while the sphere falls away. A tap sends
  nothing and says to hold the microphone (`RendelStrings.holdToSpeak`, new,
  in all six languages). A screen reader, which cannot hold, still opens
  voice mode with a tap and sends with the pill.
- The built-in recogniser no longer ends after three seconds of silence: a
  pause while the microphone is held does not send half a question.
  `onStopDictating` is what letting go calls; a host's recogniser without it
  ends by itself, as before.

## 0.59.9

- The voice is clean. It came through with loud static on a real iPhone: a
  piece of the voice cut from a longer one reached the speaker with the bytes
  after it, so one byte was played twice and every sample after it was heard
  a byte out. Each piece now goes to the speaker as exactly its own bytes.
- Every answer is read aloud by itself as its opening is written, however
  the question was asked. The Listen button under the answer's first
  paragraph is gone. The header's Voice replies switch still turns reading
  off, and starts on again for everyone: its setting is kept under a new
  name, `rendel_read_answers`. `RendelStrings.listen`, `readAloudThis` and
  `stopReading` are no longer shown, and are kept so an app that sets them
  still builds.

## 0.59.8

- Rendel's own colours follow its new brand. A marked phrase on an answer
  page, the best value in a comparison, a chosen option and a person's own
  items in a list sit on the brand's Toprak mixed into the app's ground (18%
  on a light ground, 30% on a dark one) instead of the yellow.
- `RendelTheme.deep()`, and the dark theme derived from Rendel's own light
  palette, act in a lightened Toprak (`#C87E60`, the black label on it at
  6.2:1) instead of the yellow. An app that sets its own accent keeps it.

## 0.59.7

- Every follow-up also waits as a card at the top of the thread when the
  person opens Rendel, whichever channel carried it: up to three from the last
  seven days that they have not opened or put away (`GET /v1/followups/inbox`).
- `Rendel.followupCards` lists those cards for an app that draws its own;
  `openFollowup(context, id: …)` and `dismissFollowup(id)` act on one.
- An "In the app" message shows as a banner across the top of the screen when
  the send chose Banner, and as the popup over `RendelLauncher` otherwise.
- `RendelFollowup` carries `channel` and `style`.

## 0.59.6

- A long assistant name is set as small as 65% of the heading, not 70%, before
  it is cut or the Voice replies switch gives up its word.
- The header measures the name and the switch's word in the app's own font,
  as they are drawn.

## 0.59.5

- The Voice replies switch keeps its word beside a long assistant name: the
  name is set smaller first, down to 70%, and the word goes only if it would
  not fit even then.

## 0.59.4

- A long assistant name is set smaller to fit the header instead of being cut.

## 0.59.3

- The name is whole from the first answer: the header compacts as if back and
  forward were already shown, so page one and page two share one header.
- Back and forward take a 44 pt tap.
- Listen reads dates in full ("Monday 12 October", "Pazartesi 12 Ekim") in
  English, Turkish, German, French and Spanish.
- The opening text links an https address, a markdown link or an address
  with a path; your `onOpenUrl` opens it.
- The Turkish `readAloud` string says "siz" and "yanıt". No API changes.

## 0.59.2

- The assistant's name always fits: the header checks its own width, and when
  the name would be cut short the switch drops its word and shows a speaker on
  its knob. Back and forward appear once there is a second page. Start over,
  close and the compact switch take a 44 pt tap.
- The header switch is now "Voice replies", and screen readers hear what it
  does: answers to questions asked out loud play by themselves.
- Ratings, review counts, progress, place cards and charts follow the panel's
  language ("4,6 (1.720)" in Turkish), and the stars' Semantics say the rating
  in that language. Whole numbers are grouped the way the panel's language
  groups them ("6,400" in English, "6.400" in Turkish).
- An answer that ends in a confirmation has a Listen button too: it reads the
  opening, then the card's question.
- Scrolled text no longer shows behind the name; the send button is an
  outlined circle until there is something to send.
- New strings `ratingFrom` and `numberLocale`; `autoRead` and `readAloud` have
  new wording in all six languages. No API changes.

## 0.59.1

- Every answer has a "▶ Listen" button under its first paragraph, before its
  cards. While it reads it shows "■ 0:04", the time heard, and a tap stops it.
  It replaces the speaker at the foot of the answer, and it also shows when
  the phone's own voice reads.
- The header's speaker is now an "Auto-read" switch with a visible on/off
  state. It still only reads answers to questions asked out loud. Below 360pt
  it shows without its word, which stays its accessible name.
- A comparison's pinned titles sit on a solid strip, so no row shows through.
- New strings `listen` and `autoRead` in all six languages; `readAloudThis`
  now contains the button's own word. No API changes.

## 0.59.0

**Voice**

- Someone who asks out loud hears the answer: its opening is read by itself,
  and the speaker in the header mutes that. Every other answer has a speaker
  of its own and is read on a tap.
- The voice streams, so it starts sooner. It waits for half a second of
  sound before the first word, so that word is never cut off. Music or a
  podcast playing in another app is turned down under the voice and comes
  back up after.
- The answer's words arrive at a steady pace, with its cards in step,
  instead of in bursts.
- The console's switch (Settings › Voice) turns the voice off without a
  release, as `RendelConfig.readAloud: false` does in code; either off wins.
- New dependency: `flutter_pcm_sound`. Rebuild the app fully once for the
  new plugin.

**Preference memory**

- Rendel remembers what a person tells it once, such as "always
  lactose-free", and says so under the answer, with Undo. Updated and
  forgotten preferences, and an answer based on one, are shown there too.
- A card value or form field filled in from a preference says "From your
  preferences".
- "What I remember for you" lists each preference with Forget, and Forget
  all. `Rendel.openMemory(context)` opens it from your own settings or
  privacy screen.
- 22 new `memory*` strings in `RendelStrings`, in all six languages.

**Follow-ups and push**

- When something a person asked for has news, Rendel shows it over
  `RendelLauncher` and at the top of the thread; a tap opens the
  conversation about it. The SDK asks after `init` and whenever the app
  comes back to the front, at most every ten minutes.
- An app with its own launcher reads `Rendel.followup` and calls
  `Rendel.openFollowup(context)` and `Rendel.dismissFollowup()`.
  `Rendel.isOpen` says whether the thread is on screen.
- `Rendel.setPushToken(token)` and `Rendel.handlePush(context, data)` bring
  follow-ups to the lock screen. The new `rendel_push` 0.1.0 package wires
  both to Firebase Cloud Messaging for you.
- `Rendel.track('purchase', {...})` counts a purchase towards the follow-up
  the person last opened.

No change needed beyond the new version and a full rebuild.
`RendelLauncher`'s constructor is unchanged.

## 0.58.6

**Fixed**

- Answers are read aloud on a test key again, with the speaker in the header.
  0.58.4 silenced test keys, so an app run from Xcode or `flutter run` on its
  test key never spoke; the request it was meant to answer was about other
  sources of sound. No change needed.

## 0.58.5

**Changed**

- The voice starts with the answer's first sentence instead of waiting for
  both: the API makes each sentence's voice separately and at once, and the
  SDK plays the first as soon as it lands and the next after it. In 0.58.3
  the opening was asked for as it was written, but its voice, made whole,
  was still landing after the cards. No change needed.

## 0.58.4

**Changed**

- Answers were not read aloud on a test key (`rd_pk_test_…`), and the
  speaker was not drawn there. Undone in 0.58.6. The SDK declares
  `read_aloud` to the API only when it will read, so no voice is made for a
  thread that would not play it; that part stays. No change needed.

## 0.58.3

**Changed**

- The answer's opening is read aloud the moment it is written, while the
  cards under it are still arriving, rather than once the whole answer has
  finished. The API sends a `speech` event for it and begins the voice then;
  an older API is read at the end as before. No change needed.

## 0.58.2

**Fixed**

- The voice speaks only while the app is in front: an answer that lands with
  the app in the background is not read, and putting the app away stops the
  voice. No change needed.

## 0.58.1

**Fixed**

- The natural voice was never heard on a real iPhone: it was played straight
  from the API's stream, which the device's player refuses without a length
  and byte ranges (the simulator does not ask). The voice is now downloaded
  whole and played from a temporary file, in one request. The API answers in
  byte ranges too, so 0.58.0 is heard as well. No change needed.

## 0.58.0

**Changed**

- Answers are read aloud in a natural voice (OpenAI's "nova"), streamed from
  the Rendel API, in place of the phone's own speech engine, which sounded
  robotic. The phone's voice is still used when the server sends no voice for
  an answer or it cannot be played. New dependency: `audioplayers`. Nothing to
  change in your app beyond a full rebuild for the new plugin.

## 0.57.1

**Fixed**

- On a real iPhone the answer was not read aloud while the ring/silent switch
  was on, which is most of the time: the voice played in the ambient category,
  which that switch silences (the simulator has no switch). It now plays as
  spoken audio, ducking other sound under it, and sets that again for every
  answer because the microphone puts back the category it found. No change
  needed.

## 0.57.0

**Added**

- Each finished answer's opening is read aloud, in the language the answer is
  written in, by the phone's own speech engine in a woman's voice where the
  phone names one (`flutter_tts`, a new dependency). A speaker in the thread's
  header turns it off, and the choice is kept between launches. Nothing to
  change in your app.

## 0.56.3

**Fixed**

- The built-in microphone listens in `RendelConfig.locale`, or the phone's
  language when that is null, and no longer only in `languages`. A recogniser
  hears one language, and an app with `languages: ['tr']` turned a Russian
  speaker into Turkish words; the assistant now answers in the language of what
  it heard. `languages` still picks the answer's language when a message does
  not say. No change needed.

## 0.56.2

**Fixed**

- The message box no longer takes the host app's filled text fields. An app
  whose theme sets `inputDecorationTheme` with `filled: true` saw its fill
  colour as a white plate inside the glass composer; the box's field, and the
  borderless fields on cards, now ask for no fill whatever the theme says.
  No change needed.

## 0.56.1

**Fixed**

- The composer follows the keyboard without a stutter. Its distance from the
  bottom is one sum that moves with the keyboard, so a keyboard on its way
  down no longer takes the composer below its rest above the home bar and
  springs it back up. The page is no longer built again on every frame the
  keyboard moves (only its padding follows), and the composer's blur no
  longer reaches down behind the keyboard. No change needed.

## 0.56.0

**Changed**

- The soft lights behind a question are the app's own colours: its accent,
  its composer where that has a hue of its own, and the accent's neighbours,
  each lifted to a pastel. A black, white or grey brand keeps the yellow,
  lavender and peach. Each question also lays the lights out afresh, so the
  accent's light rises from a different place each time and drifts a way of
  its own. No change needed.

## 0.55.0

**Added**

- A product shows its picture on more cards: `key_value` rows about one
  product draw it beside the title (`image_url`), a `receipt` line that is a
  product draws it before the label (`lines[].image_url`), and an
  `order_tracker` draws up to four pictures of what the order holds
  (`images`) between its head and its steps. The server keeps only a picture
  one of the app's own actions returned. No change needed.

## 0.54.1

**Fixed**

- Voice mode's glow follows the theme. It was near-white on every ground, so
  on a dark theme the words being heard all but vanished; it is now the
  ground lifted a little, and the words read on it at 4.5:1 at least.
- A spoken question is written once. The words heard go the moment it is
  sent, in the place the question is then written, and the pill takes the
  microphone's place without a fade. No change needed.

## 0.54.0

**Added**

- `info_card` draws the picture of the product or item it is about
  (`image_url`) in the icon's place: "Added to your cart" now shows which
  product. The server keeps only a picture one of the app's own actions
  returned. No change needed.

## 0.53.0

**Added**

- A confirmation card shows the picture of the product it acts on, beside its
  question, when the server sends one (`image_url` on `confirm_card`): "Add to
  cart?" now shows which product. The server sends only a picture one of the
  app's own actions returned. No change needed.

## 0.52.1

**Changed**

- The page's plain ground is `surface` (the console's Background), not
  `surfaceRaised`: the console's Appearance phone draws it so, and the phone
  now matches it. Cards stay on `surfaceRaised`. A published backdrop still
  wins.
- The assistant's name in the header is `theme.text.heading`, as the
  console's phone and the web SDK set it, instead of an overline.

An SVG logo now reaches the header too: the API serves it as a PNG, since
`Image.network` draws no SVG. No change needed.

## 0.52.0

**Added**

- `RendelBackdrop` and `RendelTheme.backdrop`: the page's ground as the app's
  own gradient (two to four colours, a direction, optional stops), published
  from the console as `theme.backdrop` and drawn under the thread, its fades
  and the wash a question is asked over, whose lights take the gradient's
  colours. The ink, its quiet steps and the accent's words are solved on the
  backdrop's colours as on the surfaces; a published backdrop no ink can be
  read on is dropped and the page keeps its plain ground. A light theme's
  backdrop is never used in the dark one.
- `RendelArrowStyle` and `RendelStyle.arrows`: the page's back and forward
  steps as chevrons (default), arrows or the iOS chevron, published as
  `theme.style.arrows`.

No change needed: without either, everything draws as before.

## 0.51.0

**Changed**

- Context providers and device reads run side by side, up to four at once,
  instead of one after another. Each provider keeps its 300 ms budget and each
  handler its own `timeout`; `app_state` keeps the providers' order and the
  results keep the order the server asked in, each under its own invocation.
  A turn that reads twice now waits for the slower read, not for both added up.
  The server can put an app back to one at a time without a release
  (`parallel_reads: false` on the app config); `RendelRemoteConfig.parallelReads`
  says which is in force.

**Fixed**

- A handler that returns more than 16,384 characters of JSON is reported as a
  failed action (`result was … bytes, over the 16384 byte limit`, logged as
  `result_too_large`), as the web SDK does. The server refuses a turn carrying
  a larger result, so one big list used to end the whole turn.

## 0.50.2

**Added**

- `RendelConfig.fontFamily` and `RendelConfig.displayFontFamily`: the family
  Rendel is set in, for an app whose font is fetched at runtime rather
  than bundled. `google_fonts` registers each family as `Family_variant`
  (`BaiJamjuree_regular`), so the plain name resolves to nothing and Flutter
  falls back to the system face without saying so; your own font object knows
  the registered name — `RendelConfig(fontFamily: GoogleFonts.baiJamjuree().fontFamily)`.
  Only the typeface: colours and corners stay in the console, and a family
  published there wins over this one.
- `RendelTheme.withFont(family, display: …)`: the same theme in another
  family, which is how the config's reaches the base theme.

## 0.50.1

**Fixed**

- A card with no picture draws the empty plate alone. It used to draw the same
  torn-image icon as a picture that failed to load, so an image the server had
  taken off the block (an address outside the app's own action results and
  allowed domains) was indistinguishable on screen from a broken one. The torn
  icon now means the picture was there and did not arrive.

## 0.50.0

**Added**

- `RendelAction.typeToConfirm`: a parameter the user types back before the
  confirm button arms. The typed value goes to the confirm endpoint, and a
  `typed_mismatch` reopens the card with the reason.
- `RendelAction.fullText` (`RendelFullText(param, current: …)`): a string
  parameter the card shows whole, with a 400-character preview and "Read
  all"; the button arms once it was read. With `current: true`,
  `Rendel.setCardSource(action, (params) async => …)` supplies the text it
  replaces and the card shows the lines that change.
- `RendelAction.confirmLabel` and `confirmLabels`: the confirm button's words.
- `title` and `titles` on `RendelSchema.string`, `number`, `integer`,
  `boolean`, `enumOf` and `list`: the parameter's name on the card, per
  language.
- The card's "Suggested after reading …" line, for a card drawn after
  reading what a customer or a third party wrote, and `RendelStrings` for all
  of the above.
- Uploads send the file's name (`X-Rendel-Filename`).

## 0.49.3

**Added**

- `Rendel.minimised`, a `ValueListenable<bool>`: true while the thread is
  shrunk into its bubble for a screen it opened. A host with its own button
  hides it while this is true, so one way in is on screen.

**Changed**

- `RendelLauncher` hides itself while the bubble is up.

## 0.49.2

**Changed**

- Turkish strings: `helpful` is "Faydalı mı?" (it was empty, so the thumbs
  stood alone), `goBack` is "Geri" (was "Vazgeç") and `irreversible` is
  "Bu işlem geri alınamaz" (was "Bu geri alınamaz"). `confirm` stays
  "Onayla".

## 0.49.1

**Changed**

- A `model_busy` error that arrives before anything was drawn is retried
  once by the SDK itself, after 3 s plus up to 2 s of jitter, with the same
  turn id. Only a second `model_busy` shows the error and Retry; other
  errors are never retried on their own. `ConversationController.autoRetryDelay`
  sets the wait (3 s by default).

## 0.49.0

**Added**

- "Helpful?" with a thumb up and down at the foot of each finished answer
  page, sent to `POST /v1/feedback`. Off unless the published config says
  `copilot.feedback: true` (Appearance › Message box) or `RendelConfig`
  sets `feedback: true`. One tap per answer; the line becomes the thanks.
- `RendelStrings.helpful`, the question beside the thumbs, in every
  language the package carries.
- Analytics events, fire and forget: `assistant_open` when `Rendel.open`
  presents the thread, and `contact_open` with the kind of channel
  (`call`, `email`, `url`) when a contact block's button is tapped, never
  its value. `RendelDispatcher.onContactOpen` carries the tap.

**Changed**

- A config fetch that cannot reach the API (a thrown error, a timeout, a
  5xx) now hides the launcher and sets `Rendel.available` false, with a
  recheck every minute until the API answers again. The config request
  times out at 8 seconds.

## 0.48.0

**Added**

- `Rendel.available`, a `ValueListenable<bool>`: false while the
  organization's usage is paused (credit spent, budget reached, a daily
  ceiling). The launcher hides itself; an app with its own entry point
  listens here. Read from `available` on the published config, re-read every
  five minutes and on resume while false.
- A `paused` notice no longer draws anything: the question is dropped, an
  open sheet closes, and the launcher hides. Open conversations finish.
- `ConversationController.hint` and a quiet line over the composer when one
  question is left under the app's usage limit (`turn.end.remaining`).

## 0.47.0

**Added**

- `notices` capability and the `notice` event: when the assistant will not
  answer on purpose (a person's usage limit, the app's budget or credit
  paused), the thread draws the notice where the answer goes, a quiet plate
  with a clock, the sentence and the app's own link when it set one, and the
  composer rests with the server's short reason ("Back tomorrow") until the
  notice lapses. `ConversationController.notice` and `resting` say so; `send`
  returns false while it rests. Never the error bar or a retry.

## 0.46.6

**Changed**

- The default `assistantName` (and the thread screen's default title) is
  `Rendel`, not `Copilot`. A name from the console or from `RendelConfig`
  still wins.
- The spoken labels and the stalled-answer message say "the assistant" in
  every language: `openCopilot`, `closeCopilot` and `copilotStalled` keep
  their names, only their text changed. The SDK's log messages say Rendel.

## 0.46.5

**Added**

- A screen opened from an answer is reported to `POST /v1/events` as a
  `screen_open` (the answer's id, the card's id and the route's name), so the
  console's Screens page can count opens against how often each screen was
  offered. Only after the route's `open` returns; never for a route that
  threw or is not registered. No change in your code.

## 0.46.4

**Added**

- `RendelAction.editable`: parameters the user may change on the
  confirmation card before confirming. The card draws a control that fits
  each (stepper, number or text field, choice, switch), sends a change to
  `POST /v1/invocations/:id/edit` after a short pause and shows the card the
  server redraws; Confirm waits while a change is on its way or was refused.
  The handler runs with the values the user confirmed.
- New strings in six languages: `cardEditInvalid`, `cardEditFailed`,
  `cardLess`, `cardMore`.

**Changed**

- An answer page keeps its question as one faint line over the answer, cut
  short when long, with a small square of the photo when one was sent.

## 0.46.3

**Changed**

- Only the first paragraph of an opening answer is the lede; the rest of
  that text reads at the body size under it.
- A map leaves room at its sides for the widest pin label, which is
  centred on its point, so a pin near the edge keeps its name.
- A product's name gets three lines.
- A slot sent with `available: false` is shown struck through and cannot
  be picked; a day the slots' title already names is not said again.
- A long pass value (a card number) takes a row of its own.
- A comparison that marks a best value says what the mark means. New
  string: `comparisonBest`.
- A tap on a bar of a bar chart reads that bar out; a second tap goes back
  to the latest.

## 0.46.2

**Added**

- `RendelAction.undoable`: a destructive action the user can still take
  back (an order that can be cancelled while it is packed). Its card does not
  say "This cannot be undone" and its confirm button is not a danger control.
  Sent in the manifest only when set, so existing manifests keep their hash.
- `RendelDictationDenied`: thrown by the built-in recogniser when the
  microphone or speech recognition is refused; a host's own `onDictate` may
  throw it too. The thread then says where to allow it, with Open Settings
  on iOS. New strings: `dictationDenied`, `openSettings`.

**Changed**

- The confirm button reads the card's `confirm_label` from the server
  ("Place order · A$8.41") and stacks above Go back when it is long. An
  irreversible destructive card's confirm is filled in danger, as on the web.
  A long detail value reads whole under its label.
- Voice mode opens when the recogniser starts listening, not behind the
  system's permission prompt.
- Charts write a dollar, pound, yen, rupee or won sign before the amount
  (A$119.04); A$ and US$ count as money for the cents rule.

**Fixed**

- A product card's stars and review count no longer overflow a narrow card.
- A progress ring's value shrinks to fit instead of ending in "...".
- An info card whose meta and body are the same line draws it once; a
  screen card leaves out the route's title when the item already says it.

## 0.46.1

**Changed**

- The opening screen has no mark: the greeting opens it, and the suggestions
  are one card with a hairline between each, not a row of chips.
- The header keeps only its controls until there is a conversation; then it
  shows the name, after the customer's logo when one is published.
- A reset arrow in the header starts a new conversation. It is drawn only once
  there is a conversation, and not while a turn is running.

## 0.46.0

**Changed**

- A form draws no control of the platform's own, as the web SDK does since
  0.23.0. A `date` opens the SDK's month in the field's row (the week
  starting where the host's locale starts it, Monday where nothing says;
  today ringed; days outside `min_date`/`max_date` drawn but not to be
  picked; the month buttons stopping at the bounds), a `time` a list of the
  day's quarter hours on the locale's 12- or 24-hour clock (a prefilled time
  off the quarter listed in its place, an empty one opening at the next
  quarter), and a `date_range` two buttons, From and To, each opening a
  month: picking From goes on to To, and clears To when it is now earlier.
  Days and times are shown in the host's language and still sent as
  YYYY-MM-DD and HH:MM (`{name}_start` / `{name}_end` for a range).
- A `select` opens its options in its row instead of a bottom sheet, with a
  search field only when it is `searchable` or has more than twelve.
- A `toggle` is the SDK's own switch, a track in the accent with a white
  knob, flipped by the whole row and still announced as toggled.
- The pickers, options and days take keyboard focus: Enter or Space picks,
  the arrows move between days, Escape closes, and closing hands focus back
  to the field.
- `Rendel.open` presents the assistant as a page sheet: 8pt under the top safe
  area, its top corners rounded and the app behind dimmed by a quarter.
  `RendelRadiusScale.hero` is 24 (was 28).
- Progress rings draw their arc in the accent (`accentEdge`), not the ink.

**Fixed**

- The action lit beside the microphone reads whole at 360pt ("Add to
  basket", "Track my order"): the microphone narrows to a circle beside it.
  Before, labels past about nine letters were cut off.
- A bar chart keeps one count of decimals across its values, money with
  cents always two ("53.40 €", not "53.4"; 48.25 is no longer "48.3"), and
  says "Today", not "in Today", before a label that is itself a when
  (`RendelStrings.readoutNow` / `readoutNowPeak`). New strings in all six
  languages: `previousMonth`, `nextMonth`, `readoutNow`, `readoutNowPeak`.

## 0.45.2

**Changed**

- `app_not_live` (a live key before the app has gone live) is reported once
  at `warning` instead of `debug`, still as one line and with nothing shown
  to the user, so a log sink that drops debug records still says why the
  launcher is hidden.

## 0.45.1

**Fixed**

- Routes and actions registered one after another right after \`init\` are
  sent as one manifest, one request at a time, the last one always the
  newest. Before, each registration sent its own request with what was
  registered so far, the server kept whichever arrived last, and a build
  could land with a screen missing.

## 0.45.0

**Changed**

- The assistant follows the device's dark mode. On a phone set to dark it is
  drawn in a dark theme: `RendelTheme.deep()` for the default theme, and
  for a theme of your own one derived from it (`RendelTheme.darkFrom`) — a
  dark ground, your accent kept wherever it still reads on one, your sizes
  and faces. An app that is always light should pass
  `RendelConfig(themeMode: RendelThemeMode.light)` to keep the old look.
- The manifest is sent at `init` even when no actions and no routes are
  registered, so the console can tell an installed SDK with no screens yet
  from one that is not installed.

**Added**

- `RendelConfig.themeMode` (`system`, the default; `light`; `dark`) and
  `Rendel.setThemeMode` for an app with an appearance switch of its own.
- `Rendel.init(darkTheme: …)` to choose the dark theme yourself.
- `themeDark` in the published config: the console's dark theme, partial,
  with what it leaves out derived from the published light palette.
- `Rendel.themeOf(context)` and `Rendel.themeFor(brightness)`;
  `Rendel.theme` is now the theme for the device's current setting.
- The config request sends `X-Rendel-SDK` (`flutter/<version>`) and
  `X-Rendel-Platform` (`ios`, `android`, `macos`, …), so the console can
  show which build connected from where.
- When the server answers the config request with `403 app_not_live` (a
  live key before the app has gone live) or `app_suspended`, the launcher is
  hidden, `open()` does nothing, and one debug line is logged with the code
  `app_not_live` or `app_suspended`; the user sees no error. The launcher
  comes back on the next answer once the app is live.

## 0.44.1

**Fixed**

- `RendelStrings.copyWith` kept 15 of its words and returned the rest in
  English, so `RendelStrings.forLocale('tr').copyWith(confirm: …)` lost the
  Turkish set. It now takes and keeps every word.
- `RendelUploadFailure` is exported from `package:rendel/rendel.dart`; it
  was reachable only through `src/`.
- `RendelConfig.onLog`'s list of codes now names every code the SDK logs.

## 0.44.0

**Added**

- `code`: code, a command or log lines on a dark plate, with a copy button.
- `product_cards` chips; `variant_picker` colour swatches and picture
  thumbnails; pros and cons in `key_points`; captions and video links in
  `media_gallery`; notes and changes on `receipt` lines; `progress` rings;
  `chart` area, horizontal-bar and stacked-bar kinds.

## 0.43.0

**Breaking**

- The package now needs Flutter 3.29 and Dart 3.7 or later, because it
  depends on `maplibre_gl` (0.27.x), which installs on nothing older. On
  Android, builds need JDK 21 and may need `ndkVersion` set to the one
  `maplibre_gl` names; see the README.

**Added**

- `place_card`: a place to go to, with open now, today's hours, a call and
  directions built from its coordinates for Apple or Google Maps.
- `map`: places on a map, drawn with MapLibre over open OpenStreetMap data
  served by OpenFreeMap. On the page it is still and scrolls with
  the page; a tap opens it full screen with pan, zoom and Open in Maps.
- `pass`: a ticket, boarding pass, pickup code, coupon or membership card.
  Its QR, Code 128, PDF417 or Aztec code is drawn by the server and painted
  module-exact; Apple's own Add to Apple Wallet button on iOS, Save to Google
  Wallet elsewhere.
- `open_url` with `external: true` (maps links only) opens in the operating
  system rather than an in-app browser.

## 0.42.0

**Added**

- `contact`: how to reach a person at your company, with only the channels
  you list under **Settings → Contact channels** in the console (phone,
  email, a help page). The assistant never hands over or promises a person.
- `rating`: your app's own question about how something went (five stars, a
  thumb or 0–10), answered with a tap and recorded through `POST
  /v1/ratings` with no model turn; asked at most once in a conversation.
- `disclosure`, `checklist` and `timeline`: folded detail, steps the user
  ticks off, and planned things in time order.
- Form bound messages now read as the web SDK's do (`fieldAtLeast`,
  `fieldAtMost`, `fieldOnOrAfter`, `fieldOnOrBefore`), and Send also checks
  date bounds.

**Breaking**

- `EmailAction` joins `UIAction` (the contact card's email channel): a
  `switch` over it with no default case needs a case for it.
- `RendelStrings.fieldMin` and `fieldMax` (new in 0.41.0) are now
  `fieldAtLeast` and `fieldAtMost`: rename them where you set them in
  `copyWith` or the constructor.

## 0.41.0

**Added**

- form v2: `multi_select`, `multiline`, `email`, `tel`, `url`, `date_range`
  and `upload` fields; `autofill` hints; number bounds, steps and a − / +
  stepper; date bounds; a search field for long selects. Values may be lists
  (a multi-select's ticks, an upload's ids) and a date range submits
  `{name}_start` and `{name}_end`.
- `RendelDispatcher.onPickFile`, `fileSources` and `onUpload` for a custom
  dispatcher that draws forms.

Upload fields appear only for an app that turned on **Files in forms** in the
console, and the server never shows a form that asks for a password, a code,
a card number, a CVV, an IBAN or an ID.

## 0.40.0

**Added**

- The `comparison` block: two to four things side by side on the same rows,
  the best value marked, the titles pinned while the rows scroll.
- Three actions, each carried out only on a tap: `call` opens the dialler with
  the number filled in, `copy` puts a value on the clipboard ("Copied"),
  `add_to_calendar` opens the device's own event editor (iOS
  `EKEventEditViewController`, Android `ACTION_INSERT`; on iOS before 17 it
  needs `NSCalendarsUsageDescription` in your Info.plist).
- Richer records: `item_list` amounts, dates, statuses, groups, ranks and
  document rows (up to 20, folding past 8); `order_tracker` ETAs that say when
  they were true, step notes and a copyable reference; `key_value` copy,
  masked values, tones and reference ranges; `info_card` people, documents
  and up to three buttons; `stat_group` "as of"; `booking_card` reference,
  status and start.

**Breaking**

- `CallAction`, `CopyAction` and `AddToCalendarAction` join `UIAction`: a
  `switch` over it with no default case needs cases for them.

## 0.39.0

**Added**

- The `choice` block: a question answered by tapping — one pick from chips,
  or one or several from a list with pictures, with an optional row to write
  your own answer in and a way to skip. The pick goes back by id and the
  block folds into its answer.
- `RendelDispatcher.onChoose` for a custom dispatcher.

## 0.38.0

**Added**

- `Rendel.registerRoute(name, title:, description:, params:, open:)`: a
  screen of your app the assistant may open. Routes ride in the manifest beside
  your actions; the server checks every one before an answer offers it, and a
  param marked `RendelRouteParam(..., fromActions: true)` must equal something
  one of your actions returned.
- The `screens` block: cards that open those screens, the first also lit
  beside the microphone. A tap calls your route's `open`, and the assistant
  shrinks into a bubble in the corner that brings the answer back as it was.
  `RendelConfig.bubbleOffset` (default 104) keeps the bubble above your own
  bottom bar.

**Breaking**

- `NavigateAction` joins `UIAction`: a `switch` over it with no default case
  needs a case for it.
- `Rendel.open()` while the assistant is up no longer stacks a second sheet; it
  returns the one there, or restores it from the bubble.

## 0.37.0

**Breaking**

- `variant_picker` options and `datetime_slots` slots no longer carry an
  `action`. A tap sends the choice by id (`selection`), which the server
  checks against the block it drew; nothing to change unless you built these
  blocks yourself, in which case drop `action` from each option.
- `RendelDispatcher` gains an optional `onSelect`. A custom dispatcher that
  leaves it null draws the options as plain content.

**Changed**

- The handshake declares the action kinds the SDK carries out
  (`reply`, `open_url`).
- A tapped option shows as chosen at once, and the question overlay says what
  was picked ("Size: 43").

## 0.36.0

**Breaking**

- The thread is gone. Every answer is a page and every card opens into its
  detail; there is no conversation of bubbles any more. `RendelConfig.answerPages`
  is removed: delete it where you set it.
- `plan_comparison` is gone from the catalog, with its renderer and the
  `RendelSizeScale.planWidth` and `recommendedShadow` values.
- Removed with the thread: `RendelSentFile` and `send(files:)`,
  `runningActionNames`, and the strings `thinking`, `runningAction`,
  `runningNamed`, `runningCount`, `runningOne` and `runningMany`. The status
  pill says what a turn is doing instead.

**Changed**

- The handshake always declares `answer_pages` and `detail_pages`.

## 0.35.0

**Changed**

- A card on an answer page opens into its detail. Tapping a product or a
  list item slides a sheet up over the page: its pictures, name and price at
  once, from the card, then the detail as it arrives (a summary, a few tags,
  one or two things to do, why it fits, the specifics). The first action is
  lit beside the microphone. Closing the sheet, with ✕ or the system back,
  puts the page back exactly as it was; opening the same card again shows it
  without asking. An item whose action is a link still opens the link.
- Two new components, `actions` (one or two buttons) and `tags`, which also
  draw in a thread. `product_cards` items may carry `images`, more pictures
  of the same thing for its detail.
- The handshake declares `detail_pages` in page mode. Strings
  `statusDetail`, `detailAsk` and `closeDetail` in all six languages.

## 0.34.0

**Changed**

- Each answer is a page of its own, by default (`RendelConfig.answerPages`
  is now `true`). The question is written over the screen as it is asked,
  never as a bubble; the screen gives way, and the answer is drawn from the
  top as one page: its opening sentence, its sections, a short verdict where
  one option was picked, and whole questions to go on with at the foot.
  `answerPages: false` keeps the thread exactly as it was.
- Back and forward are back, in a glass pill at the top of the sheet. They
  show the pages this conversation has opened, from memory; asking from an
  earlier page drops the ones after it.
- While a turn runs, the microphone gives way to a pill that says what is
  happening: thinking, checking your app, putting it together. It reads the
  new `turn.status` event; a build before this one skips it.
- Two new components, `section` (a heading for what follows it) and
  `key_points` (icon, title, a line: the reasons behind a pick, or a
  decision guide). `==phrase==` in a text block is drawn as a highlight.
- Strings `statusThinking`, `statusAction`, `statusComposing`,
  `previousPage` and `nextPage` in all six languages.

## 0.33.0

**Changed**

- Requests carry `X-Rendel-Key`, `X-Rendel-Device` and `X-Rendel-User-Token`
  instead of the `X-NC-` names. The server reads both, so nothing changes for
  a build already shipped.
- An `appKey` may start `rd_pk_`, as keys made in the console since the
  rename do, or `nc_pk_`, as the ones made before do. Both are accepted; an
  older build refuses an `rd_pk_` key, so a new key needs this version.
- `example` reads `--dart-define=RENDEL_KEY` and `RENDEL_API` (the `NC_`
  names still work).

## 0.32.0

**Breaking**

- The package is `rendel`, at `sdk/flutter/rendel`. In `pubspec.yaml`,
  rename the dependency and its path and move `ref` to `v0.32.0`:

  ```yaml
  rendel:
    git:
      url: https://github.com/neon-apps/rendel.git
      path: sdk/flutter/rendel
      ref: v0.32.0
  ```

  and change the import to `package:rendel/rendel.dart`.

**Changed**

- Every public name is Rendel's: `NeonCopilot` is `Rendel`, the `NC` types
  are `Rendel` types (`RendelConfig`, `RendelAction`, `RendelStyle`…), and
  `CopilotTheme`, `CopilotLauncher`, `CopilotEvent` and the other `Copilot`
  types are `RendelTheme`, `RendelLauncher`, `RendelEvent`. The two built-in
  themes are `RendelTheme.paper()` and `RendelTheme.deep()`, and the curve is
  `rendelEase`.
- The old names still compile, as deprecated aliases of the new ones, so a
  build moves over with its import alone and the analyzer points at what is
  left. They go at 1.0.
- The native plugin is `RendelPlugin` (Android `ai.rendel.sdk`, iOS pod
  `rendel`). Nothing to change in the host app: Flutter registers it.

## 0.31.0

**Changed**

- The blocks take the v6 soft-glass finish: every plate is the theme's glass,
  grouped rows sit in one white panel with a hairline, and nothing is a grey
  box or a solid black ring. Text contrast is unchanged; only fills, lines and
  shadows are softer.
- `NCStyle.card` defaults to `NCCardStyle.flat`. A plate is the glass alone,
  without the hairline and the long shadow. `raised` and `outlined` are still
  drawn; set `NCStyle(card: NCCardStyle.raised)` to keep the old look.
- A form is one panel of rows, each with a glyph for its kind, the label over
  the value, and "Optional" on the fields that are. The order tracker is a
  line of soft marks with the current step's name in a pill beside the title;
  its bar layout says "Step 2 of 4". A bar chart leads with its latest value
  and labels every bar. A sold-out variant is struck through and named.
- `NCConfig.apiBaseUrl` defaults to `https://api.rendel.ai`. The old address
  keeps answering; a build that sets its own is unaffected.

## 0.30.4

**Changed**

- No arrows in the header on an answer page. An assistant's header is three
  controls wide, and two of them pointing at a history nobody asked for
  crowded the one that closes it. What a question clears is gone from the
  screen; it is still recorded, and the console's Conversations shows the
  whole thread.

## 0.30.3

**Changed**

- The attach menu is the same glass as the box it opens from. It was a plate
  at 94%, so over a page with any colour on it the menu read as a second app
  rather than as the composer opening.
- The glass keeps less of the composer's colour (0.40 → 0.20). At 0.40, over
  a pale ground, it was a white plate: the page stopped at the composer's
  edge instead of passing under it. The blur is what makes it legible, not
  the fill.

## 0.30.2

**Changed**

- No working row on an answer page. A thread needs one at its foot, or the
  list simply sits there; a page is cleared the moment the question is asked,
  so the composer's own working state — at the one place the hand already is
  — says it alone. Two of them read as two things happening.

## 0.30.1

**Fixed**

- `answerPages` survives the published config arriving. `copyWith` rebuilds
  the host's config when the console's config lands, a few hundred
  milliseconds after `init`, and a field it does not carry goes back to its
  default: the build asked for answers as pages and got a thread, with
  nothing on either side to say why.
- The version the SDK reports to the server is the package's own again. 0.30.0
  announced itself as `flutter/0.29.0`.

## 0.30.0

**Added**

- `NCConfig.answerPages` gives each answer a screen of its own instead of a
  place in a thread. A question clears what is on screen and the answer is
  drawn from the top; the answers before it are a step back through the
  arrows in the header rather than a scroll back, and the question itself is
  not drawn — on a screen holding one answer the heading is the answer's own
  first line. Off by default, so a build that upgrades looks the same
  afterwards. Nothing about what is sent or kept changes with it: every turn
  is still written down, and the console shows the whole thread whichever way
  the app drew it.
- Such a build declares `answer_pages`, and the server then closes a
  substantial answer with `quick_replies` carrying a heading, an icon each
  and whole questions, which the SDK draws as cards at the foot of the page.
  To a build that does not, they stay pills in a row, where a sentence does
  not fit.

**Changed**

- `init` refuses an example's placeholder key (`nc_pk_test_...`) the way it
  refuses a key without `nc_pk_`, and both messages say where the app's key
  is: the console's Settings → API keys. A key the server does not know is
  logged as `invalid_key` with the same line, at the first config fetch,
  instead of surfacing later as a network error.

## 0.29.0

**Added**

- `NeonCopilot.pair(code)` pairs a test build with the console. The console
  shows a code like `K7Q2-M9XD`; pass what the developer types into your
  build's own pairing screen, and the console watches this device's
  conversation for the next two hours. It only watches: nothing about the
  assistant changes once paired. Test keys only, and a code works once, for ten
  minutes. It never throws: the `NCPairResult` it returns is `ok` with
  `endsAt`, or carries an `NCPairFailure` reason (`testOnly`, `notFound`,
  `rateLimited`, `failed`) and a sentence the screen can show as it is. Safe
  to call before `init`, which it waits for briefly. Each outcome is logged
  under a stable code: `paired`, `pair_test_only`, `pair_not_found`,
  `pair_rate_limited`, `pair_failed`.
- Blocks replace themselves. The assistant can name something that will change
  (a cart, an order, a set of slots) and draw it again as it changes; the
  new drawing takes the old one's place, where the conversation now is,
  instead of a second cart appearing beside the first. A size or slot the
  person picked stays picked while the new drawing still offers it (unless a
  redrawn picker names its own selection, which already reflects the tap),
  and a field that had the keyboard keeps it. A drawing older than the one on
  screen, which a retry can deliver late, is dropped and logged at debug as
  `surface_stale`. The build declares `surface_update`, and the server only
  lets the model do this for a build that does; forms that update in place
  work as before. `variant_picker` now marks the option the person tapped,
  as `datetime_slots` already did.

## 0.28.0

**Added**

- Forms update in place. When the assistant redraws a form the person has not
  sent yet — "make it a refund to my card" — the new form takes the old
  one's place instead of appearing beside it, and keeps every answer the
  person gave for a field that is still there; a field they changed
  themselves keeps their value whatever the assistant now proposes. If they
  were typing in a field, they carry on typing in the same field of the new
  form. A form that was sent is never replaced. Each message also tells the
  assistant what is in the open forms (up to three), so it answers knowing
  what was already chosen. Nothing to wire: the SDK declares this to the
  server as `form_update`.

## 0.27.0

**Added**

- Confirmation cards for console actions that change something — "book me
  in on Tuesday", "cancel my order" — when the endpoint is set to *the
  signed-in user's token*. The assistant asks the person first, as it does for
  your own write actions; once they confirm, Neon Assistant makes the call
  itself, as them, and answers with what happened. There is no handler to
  register and nothing to wire: it needs only `NCConfig.userToken` (0.26.0).
  Without a token the person is told they are not signed in, and nothing
  changes.

## 0.26.0

**Added**

- `NCConfig.userToken`: the signed-in person's current token from your own
  sign-in. The assistant can then answer from your API as the person asking —
  "my order", "my routine" — with no API key to issue: set those endpoints
  to *the signed-in user's token* in the console. It is asked for before
  every question, so return the current one (your auth library refreshes
  it), or null when nobody is signed in. It goes with the question as the
  `X-NC-User-Token` header and on to your endpoints as
  `Authorization: Bearer`; it is never stored. A function that throws costs
  that one header, not the answer.

## 0.25.1

**Changed**

- The message box is clearer glass: it keeps 40% of your composer colour
  instead of 66%, and the band behind it is lighter, so the lights and the
  thread plainly show through. The light nearest the box is a little
  stronger. Nothing to change in your code.

## 0.25.0

**Changed**

- The conversation's ground carries three soft lights in your accent — its
  own hue and two turned either way round the colour wheel, lifted to
  pastel — and the message box is glass: the lights and the thread show
  through it, blurred, under a thin light edge. The box keeps most of your
  composer colour, so its words keep their contrast. Nothing to change in
  your code. The web SDK (0.3.0) and the console's previews draw the same.

## 0.24.0

**Changed**

- The microphone opens voice mode instead of the message box. The
  conversation goes under a frosted wash in your accent, a glow rises from
  the bottom and swells with the speaker's voice, and the words are written
  in the middle as they are heard. When the speaker stops, the question is
  sent on its own, and the microphone becomes a dark pill saying what the
  assistant is doing until its answer starts. The pill stops listening and
  sends; a tap anywhere else lets the question go unsent. Nothing to change
  in your code; a recogniser of your own (`NCConfig.onDictate`) gets the
  same voice mode, without the glow following the voice.

## 0.23.0

**Added**

- The composer's "+" opens Photos, Camera and Files. Camera takes a photo
  and attaches it the moment it is taken; Files reaches PDFs, text files and
  pictures through the system's document picker, the SDK's own native code
  rather than another package. Photos and Files need no permission. Camera
  needs `NSCameraUsageDescription` in `ios/Runner/Info.plist` — add it next
  to the microphone's two lines; without it the "+" offers no Camera and
  `usage_description_missing` is logged. Android needs nothing from you.

**Changed**

- The composer is the one the console's phones draw: at rest a round "+",
  the microphone as a filled pill and a round keyboard; the keyboard opens a
  message box two lines tall, with Photos, Camera, Files and send. It floats
  over the thread on a frosted band, and settles back to rest at a tap
  elsewhere when it is empty. `NCConfig.attachIcon` now defaults to
  `NCAttachIcon.plus`.
- `NCConfig.onPickAttachment` stands in for all three sources: the "+"
  opens your picker directly.

**Fixed**

- The message box no longer sits under the keyboard. The sheet never made
  room for it; a simulator with a hardware keyboard never showed it.

## 0.22.0

**Breaking**

- `identify` no longer takes `name`, `email`, `avatarUrl` or `gender`, and
  `NCGender` is gone: 0.21.0 added them for a console page that no longer
  shows them. If you passed them, pass what the assistant should know in
  `traits` instead, for example `traits: {'name': user.name}`.

## 0.21.0

**Added**

- `identify` takes `name`, `email`, `avatarUrl` and `gender` (`NCGender`).
  They are how the person shows on the console's Users page — a photo, or a
  woman's or a man's figure when there is none — and what the assistant may
  call them. All optional, and nothing changes for a call with only
  `userId`. They travel as traits under the names the console reads; an
  email with no `@` or a photo that is not https is left out and logged.
  `traits` stays for anything else, such as a plan.

## 0.20.0

**Fixed**

- A card's link — "Go to the product", a booking's "Open the page" — now
  opens with nothing but `init`. Until now it needed `NCConfig.onOpenUrl`,
  which the quickstart never mentions, so the button was drawn and did
  nothing. The SDK opens it in an in-app browser (`url_launcher`), so closing
  the page brings the user back to the conversation. `onOpenUrl` still
  replaces it, for an app that routes links to its own screens. Nothing to
  add in your code; on Android the SDK's manifest names the browsers it may
  open, which is not a permission.

## 0.19.0

**Added**

- A card's own buttons are parts too, each with its words as a part of its
  own: the info card's `button` and `button_text`, the confirmation's
  `confirm`, `confirm_text`, `cancel` and `cancel_text`. A button part takes
  a `fill` and a `radius`; its words take a colour and a size. Nothing to add
  in your code.
- `NCPartLook(fill:, radius:)`, and `NCActionButton(part:)` for a button
  drawn as a card part.

## 0.18.0

**Added**

- The parts inside a kind of card can each have their own colour and size:
  `theme.cards.<kind>.parts` in the published config. Product cards: badge,
  title, subtitle, stars, reviews, price. Info card: title, body. List:
  title, subtitle, trailing. Order tracker: title, step, time. Confirmation:
  summary, details, warning. A part's colour, like every colour, only comes
  with a published palette. Nothing to add in your code.
- `NCCardLook(parts: {...})` with `NCPartLook` sets the same in code, and
  `CopilotTheme.part(name, style)` is how a renderer dresses one.

## 0.17.0

**Added**

- One kind of card can look different from the rest: `theme.cards` in the
  published config, keyed by block type (`product_cards`, `info_card`,
  `item_list`, `order_tracker`, `confirm_card`). Each may set its own plate
  colour, picture well, corner and build (shadow, outline or flat); anything
  it leaves out is the theme's. Nothing to add in your code.
- `CopilotTheme(cards: {...})` with `NCCardLook` sets the same in code, and
  `CopilotTheme.forCard(type)` is the theme a block of that type is drawn in.

## 0.16.0

**Added**

- The look a console publishes can change how the parts are built, not only
  their colours: `theme.style` in the published config. Nothing to add in
  your code; it arrives with the rest of the theme.
  - Plates and cards: a shadow (as before), an outline, or flat.
  - Buttons inside blocks: filled (as before) or outlined. The launcher and
    the send button keep their look.
  - `product_cards`: tiles across (as before), a list with the picture at the
    side, or full-width photographs.
  - `order_tracker`: steps down (as before), steps across, or one progress
    bar with the current step under it.
- `CopilotTheme(style: NCStyle(...))` sets the same in code; a published
  style overrides it key by key.

## 0.15.0

**Changed**

- Three of the four platform lines a host used to add are gone.
  - The paperclip needs no permission: the picker is asked for the image
    without its library metadata, which is what made iOS ask for the photo
    library. `NSPhotoLibraryUsageDescription` is no longer needed.
  - Android needs nothing: the SDK's own manifest declares `RECORD_AUDIO`,
    and `INTERNET`, which Flutter's template grants only to debug builds.
    The build merges both into the app.
  - iOS still needs `NSMicrophoneUsageDescription` and
    `NSSpeechRecognitionUsageDescription` for the microphone — Apple shows
    them in the app's name, and no package can write them. Without them the
    SDK no longer lets iOS close the app on the first press: the microphone
    is not drawn, and `usage_description_missing` says which line is absent.
- `neon_copilot` is a Flutter plugin now, for those two things: an Android
  manifest and a small iOS check of `Info.plist`. Swift Package Manager and
  CocoaPods both build it. Rebuild after upgrading; a hot restart does not
  load native code.

## 0.14.0

**Changed**

- The signed-in user survives a relaunch. 0.13 held it in memory, so every
  host had to call `identify` again in its session-restore path — code the
  quickstart does not show — or the relaunched app talked as nobody. Now
  `identify` once at sign-in and `reset()` at sign-out are the whole
  integration; the user is kept in the same device storage as the device id,
  and `reset()` removes it. Calling `identify` on every launch still works.
- `resetForTest` takes `relaunch: true`, which keeps the stored user the way
  a cold start does. It also no longer carries the thread of a test that
  ended with the sheet up into the next one.

## 0.13.0

**Breaking**

- The signed-in user rides on every turn instead of being kept by the server
  for the phone. That binding outlived the logout: after `reset()` the next
  person on the same phone talked into the last one's history. Now
  `identify` holds the user in memory and every turn carries it, `reset()`
  clears it, and a turn with nobody signed in is anonymous.

  The edit it asks of you: call `identify` on every launch that restores a
  session, not only at sign-in. The quickstart has said so since step 4 was
  written; until now the server's binding covered for an app that did not.

**Changed**

- `identify` before `init` is kept and sent once the assistant starts. It used
  to be dropped without a word.
- `identify` with a different user than the one signed in clears the thread
  on screen, so a host that forgot `reset()` at the logout does not hand one
  person's conversation to the next.
- `identify` no longer throws when the network fails. It reports
  `transport_failed` through `onLog`; the turns carry the user either way.

**Fixed**

- `reset()` with the sheet up threw a `RangeError` from the thread list as it
  swapped to the empty state.

## 0.12.2

**Changed**

- The device id survives a relaunch. It did not: without a
  `NCConfig.deviceIdStore` every cold start minted a new one, so the console's
  Users page showed one "Not signed in" row per launch of the same phone,
  per-device rate limits reset each time, and what the assistant remembered
  about a person was attached to an id that never came back. `shared_preferences`
  is a dependency now, and both stores — the device id and the config cache —
  default to it. `deviceIdStore` and `configStore` still replace them.

  Rows created before this release stay as they are; from this release on,
  one phone is one row. One *person* across phones still takes `identify`.

## 0.12.1

**Fixed**

- The SDK reports its real version. `NCConfig.sdkVersion` defaulted to the
  literal `flutter/0.1.0`, so eleven releases in every app still introduced
  itself as the first one: the console printed it beside the manifest, and a
  minimum-version floor of any height would have refused them all. The
  version now lives in one constant that a test pins to `pubspec.yaml`.

## 0.12.0

**Changed**

- The paperclip and the microphone work the moment the dependency is in.
  `neon_copilot` now depends on `image_picker` and `speech_to_text`, and the
  composer's two controls use them when the host wires nothing.

  The SDK shipped neither, on purpose: no forced plugin, no version conflict,
  the app's own permission prompt. The cost was 150 lines copied into every
  host, carrying every subtlety a microphone has, and the first real
  integration copied them and lost a day to the microphone. An assistant that
  has to be assembled is not the product.

  `NCConfig.onPickAttachment` and `onDictate` still replace the built-ins;
  `NCAttachIcon.off` and `NCVoiceIcon.off` still remove the controls.
  `onStopDictating` is read only alongside a host's own `onDictate`.

  Two things stay with the host, because the platform shows them to its
  users: the iOS usage strings in `Info.plist` (photo library, microphone,
  speech recognition) and `RECORD_AUDIO` on Android. The install page lists
  them; without the iOS ones the app is killed on the first press.

- The example app drops its own picker and recogniser and the two plugins
  behind them. It is now the shape a customer's `main.dart` takes: `init`,
  actions, a launcher.

## 0.11.4

**Changed**

- The rest of the SDK's own words move into `NCStrings`, so an assistant in a
  Turkish app is Turkish to the last label. A form said "Required" beside
  every field and "Sending…" under the answers; a receipt summed to "Total";
  a confirmation card resolved to "Expired" or "Not confirmed"; the header
  wore "Test mode"; a date field prompted "Choose a date"; a day of booking
  slots was headed "Wed 24 Sep"; and every control a screen reader names —
  open, close, message, attach, send, speak, stop, remove — was named in
  English. Thirty-six fields, in the five shipped languages, with the same
  caveat as the rest: written by the engineer, not reviewed copy.

`NeonCopilot.strings` is the set in use, for a host that draws a control of
its own beside the launcher and wants the same words.

## 0.11.3

**Changed**

- The remove control on a file waiting in the composer is a 22pt circle.
  0.10.1 said it was 20pt; it rendered at 44, half the width of the card,
  because `NCPressable` floors every target at 44pt and a decorated box handed
  that floor paints to it. The target keeps its floor. The circle is drawn in
  the middle of it, overhanging the corner as before.

## 0.11.2

**Changed**

- The error bar speaks the app's language, all of it. Its one control read
  'Try again' whatever `NCStrings.retry` said, and the sentences the SDK
  raises itself — a stream that dropped, a turn that ended without an answer,
  a confirmation that expired, a file that could not be attached — were
  English literals in the controller and the thread, drawn under a Turkish
  answer next to a Turkish composer. `streamDropped`, `noAnswer` and
  `confirmationExpired` had been in the catalog since it existed; nothing read
  them. `turnFailed`, `copilotStalled` and `attachFailed` join them.

- The sentences the server puts in that bar arrive in the app's language too.
  "That answer got too long to finish" was the one it was reported on; the
  gate messages, the busy model and the internal error go the same way, chosen
  by the same rule the answer's language is — the device's, narrowed to what
  the app declared. Every request now carries `Accept-Language`, so an
  upload the server refuses is refused in the same language.

`ConversationController.errorCode` names which error `errorText` is: the wire
code for a server's, the SDK's own for the rest. The controller still has no
strings; the words are the thread's.

## 0.11.1

**Changed**

- A dictation that fails is reported as a failure, in the app's language.
  `NCStrings.dictationFailed` is the sentence, and the host's error is logged
  under `dictation_failed`, so the console shows the platform's own code.

  It read "That could not be heard. Try again." — in English, under a Turkish
  thread — and the reason went nowhere. Worse, the example app never threw at
  all: `speech_to_text` on iOS sends `done` before the error, the handler
  closed the dictation on the first `done`, and every recogniser failure
  reached the SDK as silence. The screen said to check the microphone. The
  microphone was fine; the simulator's on-device speech model had been purged
  and the recogniser died within milliseconds of every start,
  `error_unknown (300)`.

- The example app waits one turn of the event loop before it closes a
  dictation, so an error posted behind the ending is the ending. The three
  errors that mean nobody spoke — `error_no_match`, `error_speech_timeout`,
  `error_retry` — still complete as silence.

**Documentation**

- `NCConfig.onDictate` says which ending is which — null for silence, a throw
  for a recogniser that failed — and what a simulator that fails every session
  looks like in its log.

## 0.11.0

**Added**

- A message shows what was sent with it. Pictures appear above the bubble, on
  the side the sender writes from; documents appear as a named card.

  Until now a photograph went up, the composer cleared, and the thread showed
  only the sentence — leaving the sender unsure the file had gone, and the
  answer referring to something they could no longer see.

`NcMessage.user` carries `files` for this, and `ConversationController.send`
takes them. The bytes are the composer's own preview, one step along.

## 0.10.1

**Changed**

- A file appears in the composer the moment it is chosen, wearing a scrim and
  the thread's own breathing dot until the upload lands. The picker used to
  close onto an unchanged screen while the bytes went up, which reads as a
  picker that did nothing.
- The send control is off while an upload is in flight, and a turn refuses to
  carry an attachment that has no id yet — the same fact said twice, because a
  file silently missing from a question is worse than a moment's wait.
- The remove control is smaller: 20pt rather than 24, over a 92pt card.

## 0.10.0

**Changed**

- A file waiting on the composer is drawn as what it is. A picture shows
  itself; a document shows an icon, its name and its size. Both carry a corner
  control, because picking the wrong file is the most likely thing to go wrong
  there.

  It used to be a pill with the filename in it, which read
  `image_picker_33893816-5E2E-495D-BEBB-…` — a photograph is recognised by
  looking at it, and a document by a name and a size the pill had room for
  neither of.

The bytes are kept for the preview after the upload rather than discarded.
They were already in memory when the file was picked, and a picture is the
only honest thumbnail of itself.

## 0.9.4

**Documentation**

- `NCConfig.onDictate` now says the thing that broke a working microphone:
  ask the recogniser which locales the device actually has, and only then
  request one.

  A locale with no model behind it does not degrade — `listen` fails with a
  permanent platform error the instant it starts, so the control opens and
  shuts and looks exactly like a broken microphone. 0.8.2 told hosts to pass
  the assistant's language without saying to check for it first, which turned a
  recogniser that worked in the device's own language into one that did not
  work at all. Simulators usually carry a single language; a phone set up in
  one country carries few.

  The example matches the full tag, then the language, then falls back to the
  device's own.

## 0.9.3

**Documentation**

- `NCConfig.onDictate` gains the third thing a host writing this handler has to
  know: a recogniser asked to listen while the previous session is still
  releasing the audio hardware does not start, does not raise, and does not say
  so. It is why a microphone works for the first few presses and then stops —
  each session leaves a little less room for the next.

  Cancel anything still running, give the platform a moment, and if it is still
  not listening afterwards complete the future rather than leaving a lit
  control attached to nothing. The example app does all three.

## 0.9.2

**Added**

- `NCStrings.nothingHeard`, shown when a dictation ends having captured
  nothing.

  A recogniser that cannot reach a microphone — a simulator with no audio
  input, a device that handed the audio session to something else — reports a
  clean, immediate end rather than an error. The control opened and shut under
  the user's finger and said nothing about why. It says so now, and only when
  the composer is empty too: somebody who stopped a dictation they had already
  filled in does not need telling.

## 0.9.1

**Documentation**

- `NCConfig.onDictate` warns about the ending that arrives before the
  beginning: a recogniser can report `notListening` before `listen` has been
  called, and a handler that treats every such report as the end closes the
  dictation the instant it opens. The example app guards it now and is the
  shape to copy.

Nothing in the SDK itself changed.

## 0.9.0

Dictation you can watch.

**Breaking**

- `NCConfig.onDictate` is handed a callback:

  ```dart
  onDictate: (onPartial) async {
    await speech.listen(onResult: (r) => onPartial(r.recognizedWords));
    return finished.future;
  }
  ```

  Call it with every partial the recogniser produces. Those words go into the
  composer as they are heard — which is the difference between dictation and a
  box that fills in once you have stopped talking. The return value is
  unchanged: the final text, or null.

  The edit is one parameter and one line inside your `onResult`.

**Changed**

- Pressing the microphone clears the composer before it starts listening. It
  used to leave the last transcript there for the new words to land on top of,
  which produced a sentence that was half of one thing and half of another.
  Speaking is a correction as often as it is an addition.

## 0.8.2

**Documentation**

- `NCConfig.onDictate` now says the two things that make a microphone work,
  both of which the example app was getting wrong: complete the future on
  every path a recogniser can end on, and tell it which language to listen
  for. A future that never completes leaves the SDK believing it is still
  listening — the control stays lit and the press that would stop it does
  nothing — and a recogniser left on the device's own locale listens for the
  wrong language and hears nothing.

The example app is fixed on both counts and is the shape to copy.

## 0.8.1

**Fixed**

- The working row said "Thinking" on a thread whose every other word was
  translated. `State.context` sits above whatever `build` returns, so the
  `CopilotStringsScope` created there was invisible to the State's own
  methods: the lookup found nothing and fell back to the English defaults,
  while the empty state — a child widget, under the scope — came out in
  Turkish a few pixels above it.
- The composer's prompt while a turn runs was the literal `Working…`. It is
  `NCStrings.working` now, translated with the rest.

## 0.8.0

**Added**

- `NCConfig.emptyStateTitle`, and the matching field in the console under
  Appearance. The empty thread's headline was the one line on that screen a
  customer could not write — the sentence under it has been theirs for
  releases.

  Null keeps the SDK's own, translated into whichever language the assistant
  answers in. A blank one falls back rather than clearing: unlike the line
  below it, a thread opening on nothing but a subtitle reads as a page that
  failed to load.

## 0.7.1

**Fixed**

- The empty thread's headline and its default subtitle were English literals in
  the widget rather than strings, so an assistant answering in Turkish still
  opened with "Ask anything about this app." — on the one screen where the SDK
  speaks before the user does. They are `NCStrings.emptyTitle` and
  `emptyBody` now, translated with the rest.

  `NCConfig.emptyStateBody` still wins over the second: a customer's own
  sentence beats a translation of ours.

## 0.7.0

One screen, one language.

**Changed**

- The SDK's own words — the empty state, the working row, the confirm buttons,
  the composer prompt — now choose their language the way the answer does:
  through `NCConfig.languages`, with the device deciding among the named ones
  and a device speaking none of them getting the first.

  They used to come straight off the device while the answer went through the
  list, which put a Turkish composer prompt and an English empty state on the
  same thread. Two languages on one screen, and no way for the reader to tell
  which was the mistake.

Nothing changes for an app that names no languages, or one that sets
`NCConfig.strings` itself.

## 0.6.0

The microphone, once it is listening.

**Added**

- `NCConfig.onStopDictating`: ends a dictation when the user presses the
  microphone again.

  ```dart
  onStopDictating: () => speech.stop(),
  ```

  Optional, and what turns the control into a toggle. Without it the microphone
  cannot be pressed mid-session — there is nothing for the press to do — and a
  session ends only when the recogniser decides it has, which on a pause is
  several seconds of somebody looking at a control that will not answer.

**Changed**

- A listening microphone is drawn at full strength in the accent, and breathes.
  It used to be dimmed to the disabled weight, which is the same treatment an
  upload in flight gets and the opposite message: an upload says wait, a live
  recogniser says go on, speak. Nothing moves for a reader who has asked for
  less motion; the colour carries it.

## 0.5.0

The languages an app is willing to be answered in.

**Added**

- `NCConfig.languages`: the languages this build ships strings for and whose
  transcripts its support team can read, in preference order.

  ```dart
  NCConfig(languages: ['tr', 'en', 'ru'])
  ```

  The device still decides which of them is used — a Russian phone gets Russian
  with nothing else configured. A device speaking none of them gets the
  **first**, so the order is a decision and not a detail.

`locale` is unchanged and is a different thing: one device's setting, or the
one language a host with its own picker wants this turn answered in. This is
the set that setting is chosen from.

Empty — the default — hands the choice to the list published from the console
under **Experience → Persona**, and absent that the assistant answers in whatever
it is addressed in, which is what it has always done. Nothing changes for an
app that sets neither.

## 0.4.0

Two things a user can hand the assistant, and one thing the package stopped
carrying on everyone's behalf.

**Added**

- `NCConfig.onPickAttachment`: a file the user attaches, from whatever picker
  this app already has. Return an `NCAttachment` — bytes, name, media type —
  and the SDK uploads it, shows its name on a chip in the composer, and puts it
  in front of the model on that turn. Images, PDFs and plain text, up to 20 MB.
- `NCConfig.onDictate`: speech as text, from whatever recogniser this app
  already has. What comes back lands in the composer rather than being sent, so
  it can be read and corrected first.
- `NCAttachment`, for the first of those.

Both are null by default, and null means the control is not drawn. That is the
same rule `onOpenUrl` has always had, for the same reason: a paperclip that
opens nothing is worse than no paperclip.

**Why they are hooks rather than features**

The package depends on `crypto` and `http`, and it was going to depend on a
file picker and a speech plugin. That would have been a build cost for every
app that will never use either — and a failed `pub get` for the app that
already pins a different major version of one, which cannot then install this
SDK at all. It also meant a second photo-permission prompt in an app that has
its own. So the choosing is the host's and the protocol is ours.

The example app wires both in about thirty lines, and `/docs/install` shows the
shape with `image_picker`.

**Breaking**

- The two thumbs under a finished answer are gone, with `NCStrings.ratedHelpful`
  and `ratedUnhelpful` now unused (kept, because removing them would break a
  host that sets its own strings). Nothing to edit unless you were relying on
  the rating reaching Analytics.
- The pencil in the thread header is gone. `NeonCopilot.reset()` still clears a
  thread, so a host that wants a new-conversation control can draw its own.

**Changed**

- The assistant's own prose is drawn in a bubble, mirroring the user's. Catalog
  components are not: a chart or an order tracker carries its own ground, and a
  bubble around it reads as a panel inside a panel. The bubble derives from
  `surfaceRaised`, so a published palette gets one with no new control in
  Appearance.

## 0.3.0

The message box, which was the one part of the thread a brand could not reach.

Nothing in here changes what an existing theme draws. Every role below falls
back to what the composer already used, and the SDK's own parity tests pin the
unchanged case on both sides of the wire.

**Added**

- `NCColors.composer` and `NCColors.onComposer`: the bar a user types in, and
  the words they type into it. A pair of its own rather than a fifth surface —
  the composer is the one element that stays put while the thread scrolls past
  it, and "a dark bar under a light thread" is a pairing the surface ladder
  cannot express, because the ink is solved across four grounds at once.
  Absent, the box is `surfaceHigh` with `onSurface` on it, which is exactly
  what it has always been.
- `CopilotTheme.onComposerFaint` and `CopilotTheme.composerEdge`: the prompt
  before anything is typed, and the boundary WCAG 1.4.11 asks 3:1 of. Both are
  solved on the box once the box has a colour of its own, and both hand back
  the thread's own answer until then.
- `NCConfig.attachIcon`, `voiceIcon` and `sendIcon`, with `NCAttachIcon`,
  `NCVoiceIcon` and `NCSendIcon`. Publishable from the console, like the
  launcher label beside them. A closed set of names and never an image: an icon
  a device fetches from an address in a published payload is a tracking pixel
  aimed at somebody else's users.
- `off` on the attachment and voice controls. Both are drawn disabled until
  their features land, and an app that is never going to accept a photograph
  should be able to say so rather than show a paperclip that stays grey.
  There is no `off` for send.
- `NCColors.onComposerFaint`: the prompt in the box, as a colour a brand can
  state rather than one derived from the words the user types. A placeholder
  is usually a quieter step of the typed text and sometimes is not, which is
  the distinction a single ink role cannot carry. Stated, it is rescued
  against the box like any other text; absent, it is derived exactly as it was.
- `NCConfig.composerHint`, publishable: the words in the box before anyone has
  typed, for an app that would rather prompt for something specific than for
  anything.

**Fixed**

- The composer drew the literal `'Ask anything'` and ignored
  `NCStrings.composerHint`, which has carried a translated prompt for every
  language this package ships since the strings existed. A Turkish app
  prompted its users in English while every other word on the screen was
  Turkish. Nothing failed — it just read as somebody else's app.

## 0.2.0

Appearance, and one field that can now be trusted to mean what it says.

**Breaking**

- `NCColors` gained `bubble` and `onBubble`, and their defaults are not what
  the thread drew before. A user's message used to take the ink colour with
  the ground for its words; it now takes a step of the ground with the ink for
  its words. An app that wants the near-black bubble back states it:
  `CopilotTheme.fromTokens(..., bubble: <colour>, onBubble: <colour>)`, or
  publishes the pair from the console. Nothing else about a theme moves.
- The surfaces a theme derives — raised, sunk, floating — no longer read the
  ink at all. They were mixed toward it, which meant a change to the TEXT
  colour repainted every plate; on a coloured ground it could invert the whole
  elevation model. A light theme shifts by a unit or two per channel. A dark
  one shifts more, and in the direction it should have been going.

**Added**

- `rating` and `rating_count` on a product card, drawn as five stars clipped
  to the score with the number and the count beside them. A review score used
  to have nowhere to go but the badge, as text the model had to spell.

**Changed**

- The composer is one box: what you are writing, with a row under it carrying
  the send control. An attachment and a microphone sit in that row, disabled
  and labelled as such, because both features are wanted and neither exists.
- A product card no longer crops its picture. A catalogue shot is one object
  photographed whole, and covering a fixed strip cut the top off every bottle
  on the shelf; the picture now sits contained in a tinted well.
- A message and a plate each tighten the corner nearest whoever said it —
  directionally, so a right-to-left thread swaps both sides together.
- A recorded block casts no shadow. The surface step separates it from the
  thread, and a soft drop under every answer in a column of them read as haze.
  A block waiting on an answer still floats: that elevation says there is
  something to deal with before the turn goes on.
- The composer no longer casts its shadow upward onto the blocks it covers.

## 0.1.0

First release. Flutter, iOS and Android.

- `NeonCopilot.init` with a publishable key, `open(context)` for the thread,
  and `CopilotLauncher` for the entry point.
- Twenty-one typed NCUI components, drawn as native widgets from your own
  design tokens. The model chooses from the catalog and cannot invent a
  twenty-second.
- `registerAction` with typed parameters and a risk level. `read` runs on
  request; `write` and `destructive` are proposed, and the platform renders a
  confirmation card built on the server from your own template and the
  parameters it validated.
- Context providers (`addContextProvider`) for live app state, and
  `identify` with optional backend-signed verification.
- Theming through `CopilotTheme.fromTokens`, with a contrast audit that
  refuses a palette it cannot make legible.
- Remote configuration: appearance and opening surface published from the
  console, cached on device, layered over your code config and never under it.
- Recovery built in: a dropped stream settles into a retryable error, a retry
  carries the turn's id so nothing is written or billed twice, and a
  confirmation the network lost is re-served rather than re-proposed.
