package com.flare.im.ui

object FlareCurrencyFormat {
    /** The currency symbols the kit writes before an amount (R10); any other code goes after the number. One table for every amount. */
    internal val prefix = mapOf("CNY" to "¥", "USD" to "$", "EUR" to "€", "GBP" to "£", "JPY" to "JP¥", "HKD" to "HK$")
    private val plain = Regex("^(\\d+)(?:\\.(\\d{1,18}))?$")

    /**
     * Formats a decimal currency amount: the currency's symbol (or the code after the number), the integer part
     * grouped by three, the fraction exactly as written. Never a Double. Null: not a plain non-negative decimal.
     */
    fun amountText(amount: String, currency: String): String? {
        val match = plain.matchEntire(amount) ?: return null
        val digits = match.groupValues[1]
        val whole = StringBuilder()
        digits.forEachIndexed { i, c -> if (i > 0 && (digits.length - i) % 3 == 0) whole.append(','); whole.append(c) }
        val fraction = match.groups[2]?.value
        val number = if (fraction == null) whole.toString() else "$whole.$fraction"
        val code = currency.trim().uppercase()
        prefix[code]?.let { return it + number }
        return if (code.isEmpty()) number else "$number $code"
    }

    /**
     * R11: the words a screen reader gets for an amount drawn with a currency symbol: the symbol becomes the
     * currency's name in [locale] after the number ("¥1,000.00" → "1,000.00 人民币"), so the reader never guesses at
     * "¥"; a text without a known symbol is returned as it is. A leading sign stays in front.
     */
    fun spokenAmount(text: String, locale: java.util.Locale): String {
        val trimmed = text.trim()
        val sign = trimmed.takeWhile { it == '+' || it == '-' || it == '\u2212' }
        val rest = trimmed.drop(sign.length)
        // The longest symbol first: "JP¥" before "¥", "HK$" before "$".
        val (code, symbol) = prefix.entries.sortedByDescending { it.value.length }.firstOrNull { rest.startsWith(it.value) }
            ?.let { it.key to it.value } ?: return text
        val name = runCatching { java.util.Currency.getInstance(code).getDisplayName(locale) }.getOrNull() ?: code
        return "$sign${rest.removePrefix(symbol).trim()} $name"
    }
}
