Locales = Locales or {}

--- Translated text (server/client), falls back to English.
function _L(key, ...)
    local lang = Locales[Config.Locale] or Locales.en or {}
    local str = (lang.text and lang.text[key]) or (Locales.en and Locales.en.text and Locales.en.text[key]) or key
    if select('#', ...) > 0 then
        local ok, res = pcall(string.format, str, ...)
        return ok and res or str
    end
    return str
end

--- NUI strings merged over English.
function LocaleUI()
    local out = {}
    for k, v in pairs((Locales.en or {}).ui or {}) do out[k] = v end
    for k, v in pairs((Locales[Config.Locale] or {}).ui or {}) do out[k] = v end
    return out
end
