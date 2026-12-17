# Aggiornare "Where am I?" sul Kindle

Per chi ha gia il plugin installato sul Kindle e vuole passare a una versione piu nuova.

Le impostazioni non si perdono: token, prompt, lingua, numero di pagine e lista dei modelli stanno nel file `koreader/settings/whereami.lua`, fuori dalla cartella del plugin. Aggiornando si sostituisce solo la cartella `koreader/plugins/whereami.koplugin`. Ho provato questo passaggio nell'emulatore di KOReader (installazione dallo zip, poi aggiornamento a una versione con numero piu alto): le impostazioni sono rimaste e la versione e cambiata. Non l'ho provato su un Kindle vero.

## Cosa serve

- Lo zip della versione nuova, `whereami-vX.Y.zip`, scaricato dalla pagina Releases del progetto.
- Un computer collegato al Kindle con il cavo USB. In alternativa l'accesso SSH/SFTP di KOReader (guida KOReader, cap. 2.1, punto 3, disponibile su Kindle).

## Passi

1. **Controlla la versione installata.** Apri un libro, poi Menu in alto, Strumenti, More tools, Plugin management. Tieni premuto su "Where am I?": nella finestra, sotto la descrizione, c'e la riga `Version X.Y`. Se e uguale a quella dello zip, non serve aggiornare.
2. **Facoltativo, copia di sicurezza.** Dalla memoria del Kindle copia sul computer `koreader/settings/whereami.lua`.
3. **Collega il Kindle al computer** e apri la cartella `koreader` sulla sua memoria (la stessa in cui hai installato KOReader).
4. **Elimina la vecchia cartella** `koreader/plugins/whereami.koplugin`. Eliminala tutta: se una versione nuova ha tolto o rinominato dei file, copiarci sopra lascerebbe quelli vecchi.
5. **Estrai lo zip dentro `koreader/plugins/`.** Alla fine deve esistere `koreader/plugins/whereami.koplugin/main.lua`. Se trovi `whereami.koplugin/whereami.koplugin/main.lua` hai estratto una cartella di troppo: sposta il contenuto un livello su.
6. **Espelli il Kindle** dal computer.
7. **Riavvia KOReader**: Menu in alto, icona di uscita, "Restart KOReader". Se sul tuo dispositivo c'e solo "Exit", esci e riapri KOReader dal lanciatore del Kindle. I plugin si caricano all'avvio, quindi senza riavvio resta in uso la versione vecchia.
8. **Verifica.** Ripeti il passo 1: la riga `Version` deve essere quella nuova. Poi seleziona una parola in un libro, tocca "Where am I?" e controlla che arrivi una risposta.

## Se qualcosa non va

- **Il plugin non compare:** controlla la posizione dei file (passo 5) e che in Plugin management non sia disattivato.
- **Errori dopo l'aggiornamento:** torna alla versione di prima ripetendo i passi 4-7 con lo zip vecchio (tieni sempre gli zip precedenti). Se la versione nuova ha cambiato le impostazioni, il `CHANGELOG.md` lo scrive nella sezione di quella versione: in quel caso rimetti la copia di sicurezza del passo 2.
- **Tornare a una versione piu vecchia** mantiene le impostazioni. Quelle introdotte dopo, semplicemente, vengono ignorate.

## Alternative

- **Senza cavo:** attiva il plugin SSH di KOReader (guida, cap. 12.2) e copia i file con un programma SFTP. La guida avverte di non lasciare l'accesso SSH senza password su reti non fidate.
- **Eliminare dalla schermata del plugin:** in Plugin management, tenendo premuto su "Where am I?" dentro un libro, c'e "Delete plugin". Sostituisce il passo 4, ma i nuovi file vanno comunque copiati dal computer.
