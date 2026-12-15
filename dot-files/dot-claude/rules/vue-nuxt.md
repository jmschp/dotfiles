---
paths: ["**/*.vue", "**/nuxt.config.*", "**/*.spec.ts", "**/*.test.ts"]
---

# Vue / Nuxt (personal defaults)

- Don't fire un-awaited fetches at the top level of `<script setup>`; put them in `onMounted` or use the framework's data-fetching composable.
- In Nuxt tests, mock auto-imports with `mockNuxtImport`; `vi.stubGlobal` doesn't intercept them.
- After a fresh install (new worktree, `npm ci`), run `npx nuxt prepare` before vitest or vue-tsc; both extend the generated `.nuxt/tsconfig.json`.
- In SSR, `watch` callbacks never run on the server: derive render state with `computed`, or the server HTML goes stale and hydration mismatches.
- `useRoute()` doesn't update while no page is mounted (for example while an error boundary shows its slot). Watch `useRouter().currentRoute` for route changes that must always be seen.
- With `@pinia/nuxt`, a store or pinia-orm repo written after an `await` (an `onResponse`, a fetch callback) may hit another request's pinia, or none after `app:rendered`. Bind it to the request: `useRepo(Model, useNuxtApp().$pinia)`.
- A type that another file imports lives in a `.ts` file under a `types/` folder: ESLint can't read types declared in a `.vue` file, and Nuxt registers every `.ts` file in a components directory as a component.
- Format dates through one helper in a fixed time zone, so SSR and the browser render the same day; run the test suite under a distant `TZ` to catch it.
