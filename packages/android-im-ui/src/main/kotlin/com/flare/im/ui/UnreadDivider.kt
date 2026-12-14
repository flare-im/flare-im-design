package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp

/** Marks the first unread row, independent of the unread count. */
@Composable
fun UnreadDivider() {
    val accent = flareColors().primaryText
    val rule = Modifier.width(44.dp).height(1.dp).background(accent.copy(alpha = 0.4f))
    Row(
        Modifier.fillMaxWidth().padding(vertical = 14.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(rule)
        Text(flareStrings().unreadDivider, color = accent, fontWeight = FontWeight.Normal, fontSize = FlareSizes.fontSizeMd)
        Box(rule)
    }
}
