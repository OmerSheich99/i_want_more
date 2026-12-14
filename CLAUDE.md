# CLAUDE.md — "I Want More" (אני רוצה עוד)

Read this file fully at the start of every session. It is the single source of truth for how we work.

## 1. What this project is
An AAC (Augmentative & Alternative Communication) + nutrition-tracking app for non-verbal / minimally verbal
children on the autism spectrum in special-education kindergartens, plus the kindergarten staff and parents.
Course project: "פיתוח אפליקציות מובייל חכמות", Kinneret College. Sole developer: **Omer Sheich (עומר שייך)**.

Background docs (read before planning anything):
- `docs/project-context.md` — users, problem, full feature brainstorm, decisions taken.
- `docs/PRD_I_Want_More_v1.0.pdf` — product-level PRD (37 functional requirements, MoSCoW in section 7).
- `docs/sprint-01-assignment.md` — what the current sprint must deliver and how it is graded.
- `docs/PRD_guidelines.pdf` — course guidelines for writing a PRD (local only, gitignored).
- `docs/prd/` — one PRD per feature (written BEFORE the feature is coded).

## 2. Current sprint: Sprint 01 (deadline Tue 15.12.2026 23:59)
Deliver **3 new features**, each with: its own PRD in `docs/prd/` + full working implementation integrated
in the app + a clean commit history. A basic app that works beats an ambitious app that breaks.

Sprint 01 features (status kept up to date here):
| ID | Feature | PRD file | Status |
|----|---------|----------|--------|
| F1 | Meal start & handwashing (FR-08, FR-09, FR-13) | `docs/prd/F1-meal-start-handwashing.md` | Done (implemented, verified on emulator, PRD mapping synced) |
| F2 | Child choice board with TTS (FR-10, FR-11, FR-12) | `docs/prd/F2-choice-board.md` | Done (implemented, verified on both emulators, PRD mapping synced) |
| F3 | Kitchen dashboard & meal closing (FR-15, FR-16, FR-21) | `docs/prd/F3-kitchen-dashboard.md` | Done (implemented incl. FR-3.10, verified on both emulators, PRD mapping synced) |

### Open items (keep current; remove a line only when it is done)
- **Hebrew TTS voice.** Checked 14.12.2026 through the app log line `TTS: using <lang> (voice data installed: …)`.
  Pixel_10_Pro_XL emulator: he-IL voice installed, offline voice `he-il-x-hec-seanet-embedded`, speaks.
  Pixel_Tablet emulator: on 14.12 morning voice data was NOT installed (online voice
  `he-il-x-hec-server`, silent offline: NFR-1.7 risk). Omer then installed the Hebrew voice manually
  in the TTS settings; since then: `installed: true`, offline voice `he-il-x-hec-lstm-embedded`.
  It does NOT download by itself: every device needs the manual install below (goes into README).
  **Manual install of the Hebrew voice (README instruction):** Settings → System → Languages →
  Text-to-speech output → Speech Services by Google → ⚙ (settings) → Install voice data → Hebrew
  (עברית) → download, while online. Then check in the app log, or by listening, that it speaks
  with the device offline. Re-check offline on the real kindergarten tablet.
  **How TTS is verified:** the emulators give Omer no sound, so on emulators TTS is checked from the
  log only: the app line `TTS: using …`, then the engine lines `Synthesis request` / `TTS dispatch`
  (which voice) and `AudioTrack: stop(...) called with N frames delivered` (audio was produced).
  Each feature's verification step reports these for both emulators. Omer will check the actual
  sound himself on his physical tablet (USB / Wireless debugging).
- **Layout on small screens.** S03 tablet layout fixed in `5520040` (checked on Pixel_Tablet and
  Pixel_10_Pro_XL). Remaining, phone only: on a phone in landscape a "בארוחה" card scales its content
  down, so the "סיום אכילה" button is below 48 dp there. The target device is a tablet, where it is
  full size. S04: the picture box sits ~40 dp right of centre because "play again" shares its row.
  S05 (choice board): food tiles are ~105 dp on the phone in landscape (tablet: ~230 dp), below
  the 120 dp rule; noted as a known deviation in the F2 PRD mapping.
  S07 (kitchen dashboard): on the phone the lists scroll (third total and "עוד לא בחרו" below the
  fold); on the tablet everything fits. Noted as a known deviation in the F3 PRD mapping.
- **README.md**: system description, features, setup & run, Screen Pinning instructions (PRD F1 §14),
  Hebrew voice installation (above).
- **`docs/feature-ownership.md`**: table of features and owner.
- **Repo check (Omer)**: Public repo, link opened in an Incognito window, no secrets.

Approved scope decisions (Omer, 14.12.2026):
- Flow: staff picks meal → child → handwashing "before" → choice board → "done" saves the plate.
- F1: the "after" handwashing is NOT shown right after "done" (the child still eats). Staff triggers it
  separately from the meal screen with a button ("finished eating → handwashing").
- F3: includes "close meal": resets the dashboard and keeps all selections as history.
- Out of scope in Sprint 01: login (FR-01–03) and management screens for children/foods/safe board/menu
  (FR-04–07). These come from fixed seed data.
- Feature PRDs: follow the 15 course sections in order. A section that does not apply gets one line only.
  Put the detail into requirements, acceptance criteria and the implementation mapping table.

## 3. Workflow (mandatory order, per feature)
1. **PRD** — write `docs/prd/F<n>-<slug>.md` using the template in section 6. Omer approves it.
2. **Plan** — list files to create/change and the steps. Omer approves.
3. **Implement** — in small steps; the app must compile after each step.
4. **Verify** — `flutter analyze` clean, run on the Android emulator, walk the acceptance criteria.
5. **Sync PRD ↔ code** — update the PRD's "Implementation mapping" table so every requirement points to real files.
6. **Commit** locally (see section 5). Update the status table above.
Never start the next feature while the current one is broken.

## 4. Tech decisions
- Flutter (stable) + Dart, **Android only**, target: cheap tablet, **landscape** for child/staff screens.
- UI language: **Hebrew, RTL** (`Directionality`/`locale: he`). Code, identifiers, comments, commits: English.
- State management: `provider` (ChangeNotifier). Keep it simple.
- **Data in Sprint 01: local only** (`shared_preferences` with JSON) behind a repository interface
  (`abstract class XRepository` + `LocalXRepository`), so Firebase (Auth/Firestore/Storage, as decided in the
  PRD) can replace it in a later sprint without touching UI code.
- TTS: `flutter_tts` (Hebrew; the emulator may lack a Hebrew voice — fail silently, never crash).
- Ask Omer before adding any package not listed here.

### Project structure
```
lib/
  main.dart            # app entry, theme, RTL, routes
  core/                # theme, constants, shared widgets, utils
  models/              # plain data classes (toJson/fromJson)
  data/                # repositories (interfaces + local implementations), seed data
  features/<feature>/  # screens + widgets + controllers of one feature
assets/images/foods/   # food photos (free-licence only; note source in assets/CREDITS.md)
docs/                  # PRDs and course docs
```

### UX rules for the child interface (non-negotiable)
- Fixed positions: an item never moves between sessions. Empty slot stays empty (food not on today's menu).
- Large touch targets (≥ 120 dp tiles), calm colours, no flashing, no sudden sounds, minimal text.
- Real photos preferred over abstract icons; placeholder allowed until photos are added.
- No destructive action is reachable from the child screen.

## 5. Git rules
- Omer pushes to GitHub himself. **Never run `git push`**, never change remotes, never force anything.
- Commit locally after each verified step. Conventional commits, scoped by feature:
  `feat(meal-board): add fixed 3x3 food grid`, `docs(prd): add F2 handwashing PRD`, `fix(...)`, `chore(...)`.
- One logical change per commit. Never commit build outputs, IDE files, or anything secret
  (API keys, `google-services.json`, `firebase_options.dart`, `.env`). Keep `.gitignore` up to date.
- `.gitignore` must always contain `docs/PRD_guidelines.pdf` (lecturer's material, not ours to publish).
  Add it right after `flutter create` generates the default `.gitignore`.
- The repo is public: assume everything committed is visible to the lecturer.

## 6. Feature PRD template
**The course guidelines in `docs/PRD_guidelines.pdf` take priority.** Follow their structure and
section names exactly; use the template below only to fill gaps the guidelines don't cover.
```
# PRD — F<n>: <Feature name>
Owner (אפיון ופיתוח): Omer Sheich | Sprint: 01 | Version / date:
1. Background & problem (link to PRD v1.0 sections)
2. Goal & success metrics
3. Users & user stories ("As a <user>, I want…, so that…")
4. Functional requirements (FR-<n>.1 …, with MoSCoW priority; reference PRD v1.0 IDs)
5. Non-functional requirements (accessibility, performance, sensory-friendly UX)
6. UX flow & screens (step list / ASCII wireframe)
7. Data model (entities + fields used by this feature)
8. Acceptance criteria (testable, Given/When/Then)
9. Out of scope for this sprint
10. Dependencies & open questions
11. Implementation mapping (FR → file/class) — filled after implementation
```
PRDs are written in **Hebrew** (they are submitted to the lecturer). Exported to PDF for Moodle.
In Hebrew (RTL) text, use ← for 'next/leads to', never →.
Export with `python tool/prd_to_pdf.py docs/prd/<file>.md` and check the PDF pages before committing.

## 7. Definition of done for the sprint
- [ ] 3 features × (PRD + working code + commits)
- [ ] App builds and runs, navigation between all screens works, no crash in basic use
- [ ] Every PRD matches what is actually implemented
- [ ] `README.md`: system description, features, screenshots (optional), setup & run instructions
- [ ] `docs/feature-ownership.md`: table of features and owner
- [ ] No secrets in the repo; repo is Public; link checked in an Incognito window (Omer)
