# Deploy **বল্টু মামার গলি (Boltu Mamar Goli)** to GitHub Pages

The production build is already exported into [`docs/`](docs/) using single-threaded WebAssembly (`variant/thread_support=false`), so it runs directly on GitHub Pages with **zero** custom header setup across Chrome, Safari, Firefox, Edge, Android, and iOS.

## Production Build Contents (`docs/`)
- `docs/index.html` — Game loader & pure-Bangla loading screen
- `docs/index.js` + audio worklets — Engine runtime
- `docs/index.wasm` (~31 MB) — Single-threaded WebAssembly binary (under GitHub's 100 MB limit)
- `docs/index.pck` (~7.4 MB) — Packed game assets, scripts, 3D models & Bangla voices
- `docs/.nojekyll` — Tells GitHub Pages to serve assets directly without Jekyll

---

## 1. Preview Locally First (Optional)
```bash
python3 -m http.server 8080 --directory /Users/safayetjamil/tongturf/docs
```
Then open `http://localhost:8080` in your browser.

---

## 2. Push to GitHub & Publish on GitHub Pages
1. Create a new repository on GitHub (for example, `tongturf`).
2. Run these commands inside `/Users/safayetjamil/tongturf`:
   ```bash
   git init -b main
   git add .
   git commit -m "Deploy Boltu Mamar Goli to GitHub Pages"
   git remote add origin https://github.com/<YOUR_USERNAME>/<YOUR_REPO>.git
   git push -u origin main
   ```
3. On GitHub, go to **Settings → Pages → Build and deployment → Source**:
   - Choose **GitHub Actions** (recommended — uses `.github/workflows/deploy-pages.yml` automatically), **OR**
   - Choose **Deploy from a branch** → Branch: `main` → Folder: `/docs` → **Save**.

Your game will be live within ~1–2 minutes at:
`https://<YOUR_USERNAME>.github.io/<YOUR_REPO>/`

---

## 3. Re-Exporting After Future Edits
Whenever you update the game in Godot, rebuild `docs/` with:
```bash
/Users/safayetjamil/Downloads/Godot.app/Contents/MacOS/Godot --headless --path /Users/safayetjamil/tongturf --export-release "Web" /Users/safayetjamil/tongturf/docs/index.html
```
Then commit and push `docs/` to `main`.
