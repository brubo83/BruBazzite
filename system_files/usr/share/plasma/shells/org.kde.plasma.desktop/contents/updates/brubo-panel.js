// BruBazzite: impostazioni predefinite della barra (pannello in basso).
// Gira una volta per ogni utente all'avvio di Plasma; viene anche aggiunto
// al layout predefinito, così i nuovi utenti partono già con questa barra.
//   Posizione: in basso      Allineamento: centro      Larghezza: adatta al contenuto
//   Visibilità: evita le finestre   Opacità: adattiva  Fluttuante: pannello e applet
//   Altezza: 46
(function () {
    const all = panels();
    for (let i = 0; i < all.length; ++i) {
        const p = all[i];
        if (p.location !== "bottom" && all.length > 1) {
            continue;
        }
        p.location = "bottom";
        p.alignment = "center";
        p.lengthMode = "fit";
        p.hiding = "dodgewindows";
        p.opacity = "adaptive";
        p.floating = true;
        p.floatingApplets = true;
        p.height = 46;
    }
})();
