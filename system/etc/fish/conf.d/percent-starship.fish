# Percent Linux Fish integration.
# Keep the prompt renderer shared with the rest of the terminal stack:
# Starship owns the prompt; Fish only initializes its Fish integration.

if status is-interactive
    set -g fish_greeting

    if not set -q STARSHIP_CONFIG
        set -gx STARSHIP_CONFIG /etc/percent/starship.toml
    end

    if command -q starship
        starship init fish | source
    end
end
