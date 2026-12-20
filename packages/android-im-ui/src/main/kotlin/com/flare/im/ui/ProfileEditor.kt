package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics

/** What the editor holds while it is open: the host keeps it to survive leaving the page (`FlareProfileDraft`). */
data class FlareProfileDraft(val name: String, val signature: String) : java.io.Serializable

/**
 * Profile editor — avatar, nickname (24), signature (60), then cancel and save. Spec: Profile/ProfileEditor (`ProfileEditor`).
 *
 * The avatar and camera badge ask the host to pick a picture ([onPickAvatar]).
 * Save is off while the name is blank or the host is [busy]. Enter
 * in the nickname saves. With [draft] and [onDraftChange] the host keeps the typing across navigation; a new [user]
 * id starts over from that user and drops the draft.
 */
@Composable
fun ProfileEditor(
    user: UserProfile,
    /** Field / button labels — overridable so hosts can localize them. */
    labels: FlareProfileEditorLabels = FlareProfileEditorLabels.from(flareStrings()),
    busy: Boolean = false,
    /** The host's kept draft; null starts from [user]. */
    draft: FlareProfileDraft? = null,
    onDraftChange: ((FlareProfileDraft?) -> Unit)? = null,
    onSave: ((name: String, signature: String) -> Unit)? = null,
    onCancel: (() -> Unit)? = null,
    onPickAvatar: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val initial = FlareProfileDraft(user.name, user.signature ?: "")
    var value by remember(user.id) { mutableStateOf(draft ?: initial) }
    LaunchedEffect(draft) { if (draft != null && draft != value) value = draft }
    var seenUser by remember { mutableStateOf(user.id) }
    LaunchedEffect(user.id) {
        if (seenUser != user.id) { seenUser = user.id; value = initial; onDraftChange?.invoke(null) }
    }
    fun update(next: FlareProfileDraft) { value = next; onDraftChange?.invoke(next) }
    val canSave = !busy && value.name.isNotBlank() && onSave != null
    val save = { if (canSave) onSave?.invoke(value.name, value.signature) }

    Column(Modifier.fillMaxWidth().padding(FlareSizes.spacingLg)) {
        Box(
            Modifier.align(Alignment.CenterHorizontally)
                .clickable(enabled = !busy && onPickAvatar != null, role = Role.Button) { onPickAvatar?.invoke() }
                .semantics(mergeDescendants = true) { contentDescription = strings.changeAvatar },
        ) {
            Avatar(userId = user.id, displayName = value.name.ifEmpty { user.name }, avatarUrl = user.avatarUrl, localPath = user.avatarLocalPath, size = 80.dp)
            Box(
                Modifier.align(Alignment.BottomEnd).offset(x = FlareSizes.spacing3xs, y = FlareSizes.spacing3xs)
                    .background(colors.primary, CircleShape).padding(FlareSizes.spacing2xs),
            ) {
                FlareIcon("camera", size = FlareSizes.iconSizeXs, tint = colors.messageOutgoingForeground)
            }
        }
        Spacer(Modifier.height(FlareSizes.spacingLg))
        Text(labels.nickname, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg)
        Input(value = value.name, onValueChange = { update(value.copy(name = it)) }, placeholder = labels.nickname,
            maxLength = NICKNAME_MAX, clearable = true, disabled = busy, onSubmit = save)
        Spacer(Modifier.height(FlareSizes.spacingMd))
        Text(labels.bio, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg)
        Input(value = value.signature, onValueChange = { update(value.copy(signature = it)) }, placeholder = labels.bioPlaceholder,
            multiline = true, maxLength = SIGNATURE_MAX, disabled = busy)
        Spacer(Modifier.height(FlareSizes.spacingLg))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
            Box(Modifier.weight(1f)) {
                Button(label = labels.cancel, variant = FlareButtonVariant.Secondary, block = true,
                    maintainTouchTarget = true, disabled = busy || onCancel == null, onClick = onCancel)
            }
            Box(Modifier.weight(1f)) {
                Button(label = labels.save, block = true, loading = busy, maintainTouchTarget = true, disabled = !canSave, onClick = save)
            }
        }
    }
}

private const val NICKNAME_MAX = 24
private const val SIGNATURE_MAX = 60

/** Localizable labels for [ProfileEditor]. Defaults keep today's English copy. */
data class FlareProfileEditorLabels(
    val nickname: String = FlareStrings().profileEditorNickname,
    val bio: String = FlareStrings().profileEditorBio,
    val bioPlaceholder: String = FlareStrings().profileEditorBioPlaceholder,
    val cancel: String = FlareStrings().cancel,
    val save: String = FlareStrings().profileEditorSave,
) {
    companion object {
        fun from(strings: FlareStrings) = FlareProfileEditorLabels(
            strings.profileEditorNickname,
            strings.profileEditorBio, strings.profileEditorBioPlaceholder, strings.cancel, strings.profileEditorSave,
        )
    }
}
