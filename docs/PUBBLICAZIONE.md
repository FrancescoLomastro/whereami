# Pubblicare e rilasciare nuove versioni

KOReader non ha un negozio di plugin: i plugin esterni si installano e si aggiornano a mano (guida KOReader, cap. 12.1). "Pubblicare" quindi significa: un repository, uno zip per ogni versione, e istruzioni chiare. L'aggiornamento per chi lo usa e in `docs/AGGIORNAMENTO-KINDLE.md`.

## Prima volta

1. Crea un repository (per esempio su GitHub). La radice e questa cartella di progetto: README, `docs/`, `tools/` e `whereami.koplugin/`.
2. Scegli una licenza e aggiungi il file `LICENSE`. La scelta e tua: senza licenza nessun altro puo legalmente riusare il codice. KOReader e distribuito con licenza AGPL-3.0 (file COPYING). Questo e un promemoria, non un parere legale. Se il plugin e stato scritto usando strumenti o tempo dell'azienda, chiedi prima a chi e competente se e come puoi pubblicarlo.
3. Aggiungi al repository il topic `koreader-plugin`: la guida di KOReader (cap. 12.1) rimanda alla pagina GitHub di quel topic per trovare i plugin.
4. Prima di pubblicare rileggi l'avviso sui termini di Google: i termini aggiuntivi dell'API Gemini dicono che chi mette a disposizione di utenti nello Spazio economico europeo, in Svizzera o nel Regno Unito un'applicazione che usa l'API deve usare i servizi a pagamento. Non so se valga per un plugin che ognuno usa con la propria chiave: se lo pubblichi, scrivilo nel README e lascia a chi lo usa la verifica.

## Ogni nuova versione

1. Cambia `VERSION` in `whereami.koplugin/_meta.lua` (per esempio da `"1.0"` a `"1.1"`). Quel numero compare in Plugin management.
2. Aggiungi una sezione in `CHANGELOG.md`, con una frase "Aggiornando da ..." se serve fare qualcosa a mano.
3. Esegui `bash tools/smoke-test.sh`. Deve finire con `SMOKE TEST: OK`.
4. Esegui `python3 tools/build_release.py`. Crea `dist/whereami-vX.Y.zip` con la sola cartella del plugin, e si ferma se trova qualcosa che somiglia a una chiave API.
5. Crea il tag `vX.Y` e fai il push.
6. Sulla pagina del repository, Releases, nuova release: scegli il tag, allega lo zip, incolla le note dal CHANGELOG.

## Regole per non rompere le impostazioni di chi aggiorna

- Le impostazioni stanno in `settings/whereami.lua`, fuori dalla cartella del plugin, e per questo sopravvivono all'aggiornamento.
- Una impostazione nuova deve avere un valore predefinito nei getter di `whereami_settings.lua`: chi aggiorna non deve reinserire nulla.
- Non rinominare e non eliminare chiavi gia salvate (`active`, `tokens`, `models_cache`, `quick_prompt`, `answer_language`, `pages_before`). Se serve cambiarne il formato, aggiungi una migrazione eseguita all'avvio e scrivilo nel CHANGELOG.
- Numerazione: cambia il secondo numero per novita compatibili (1.0, 1.1, 1.2), il primo quando serve un intervento a mano.

## Non ancora fatto

- Controllo degli aggiornamenti dentro il plugin (scaricare la release da GitHub direttamente dal Kindle). Lo fa per esempio il plugin Assistant. E un lavoro a parte.
