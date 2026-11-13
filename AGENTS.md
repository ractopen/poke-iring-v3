# Agent Guidelines

- Never run heavy Android or web production builds (`flutter build apk`, `assembleRelease`, Gradle release builds, `next build`) on the local machine. Use GitHub Actions (`.github/workflows/mobile-android-apk.yml`, `.github/workflows/mobile-pages.yml`) and Vercel (`.github/workflows/download-web-ci.yml`).
- Run lightweight checks locally: `node scripts/verify-contracts.mjs`, `node scripts/verify-contracts.mjs --strict`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `pnpm --filter poke-iring-admin exec next typegen`, `pnpm --filter poke-iring-admin exec tsc --noEmit`, and `pnpm --filter poke-iring-admin lint`.
- Never commit secrets (`GEMINI_API_KEY`, Firebase Admin private keys, keystores, `google-services.json`, `.env.local`).
- Never deploy `firebase/firestore.rules` or `firebase/storage.rules` standalone against the shared `poke-iring` Firebase project without first merging active v1 and v2 rules blocks.
- Keep UI labels, documentation, logs, and commit messages clean with zero generic emojis.
- Always author commits strictly under the `ractopen` Git identity (`user.name = "ractopen"`, `user.email = "197402134+ractopen@users.noreply.github.com"`).
