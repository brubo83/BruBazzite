# Al login: se l'utente non ha ancora una configurazione di Haruna,
# copia quella predefinita (vale anche per gli utenti di dominio).
if [ -n "$HOME" ] && [ -w "$HOME" ] && [ ! -f "$HOME/.config/haruna/shortcuts.conf" ]; then
    mkdir -p "$HOME/.config/haruna" 2>/dev/null && \
    cp /usr/share/brubo/haruna-shortcuts.conf "$HOME/.config/haruna/shortcuts.conf" 2>/dev/null && \
    chmod 644 "$HOME/.config/haruna/shortcuts.conf"
fi
