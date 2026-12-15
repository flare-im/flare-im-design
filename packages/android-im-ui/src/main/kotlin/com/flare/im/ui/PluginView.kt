package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.isActive

/**
 * Visual arrangement only; all layouts share the guarded confirmation/form/action runner. [Page] is a plugin page's:
 * each top-level action placed by its role and the page archetype (R2 of docs/plugin-experience.md). [Quick] is the
 * overview card's key row (R2.1): equal widths 48 high on a phone, natural widths of at least
 * `component.actionMinWidth` otherwise. [Groups] is an account's services (R2.1): list cards by `group`, chevrons on
 * destinations only, the danger actions in a centred card of their own.
 */
enum class PluginViewActionLayout { Inline, Compact, List, Page, Quick, Groups }

/** A page header key handed to the view to run (confirm, form, then the action): a new [token] runs it again. */
internal data class PluginExternalRun(val actionId: String, val token: Int)

internal fun pluginInlineFormHeading(value: String?): String? = value?.trim()?.takeIf { it.isNotEmpty() }

/**
 * Plugin card — the core SDK's resolved plugin view drawn as a kit business card. Spec: Message/PluginView
 * (`PluginView`). Render facts follow `spec/plugin-view-vectors.json`.
 *
 * No plugin code, path or URL is executed: actions go out as opaque ids with the viewer's selection or form values
 * ([onAction] (id, payload)) and the host invokes them.
 * - Upgrade required ([PluginUnavailableReason.UpgradeRequired]): the title and [FlarePluginUpgradeNotice] (card) instead
 *   of the reason line — "更新应用后查看" and "去更新" when [upgradeStatus] says a build is offered and the host passes
 *   [onUpdate], else only the copy.
 * - Vocabulary 2 blocks (PluginBlocksExtra.kt): a section's blocks under its collapsible label; stats; a chart; an image
 *   the host resolves ([resolveImage], never a URL in the view); a QR code whose refresh key hands the host the query
 *   ([onQrRefresh]); a hero and a banner whose keys run like the footer keys; steps; a timeline. Fields, stats, heroes
 *   and cells with a `count` or `duration` format draw compact counts and durations in the viewer's words.
 * - Shell: card width `componentRichCardWidth` (within the parent), radius lg, a hairline border and the card shadow; the
 *   title row carries [icon] (a kit icon name). [embedded] drops the shell and the title row (the detail sheet);
 *   [inset] [PluginViewInset.Sheet] pads the view like [PluginForm] (spacing md on top, lg at the sides, xl at the
 *   bottom), so it goes straight into a kit [BottomSheet], and [PluginViewInset.SheetTop] does the same without the bottom
 *   inset for a view with more of the sheet under it (a preface above the form). The inset pads every state: the embedded
 *   body, available or not, and a card shell kept in a sheet (around it). `available` false shows only the title
 *   (embedded, which has no title row: as one line of secondary text).
 * - Actions: style danger → the danger key, primary → the primary key, else the secondary key. `confirm` asks in the kit
 *   [DangerConfirm] first; `form` collects [PluginForm] in the kit [BottomSheet], whose submit emits
 *   `onAction(id, PluginActionPayload(formValues = …))`.
 * - Choices: confirm or cancel a single choice draft. RSVP replies remain immediate. A multiple choice uses the
 *   action label. `maxSelections` caps the draft: once it is full the other options are dimmed and take no taps, the chosen
 *   ones stay tappable, and the footer opens with "最多选 n 项"; a selection above a lowered cap can only shrink. The
 *   submitted options show at once and revert when [error] turns non-empty; a new [view] settles them.
 * - Settling: the host increments [settleToken] once per finished action, after setting that result's [error] and
 *   [formErrors]. A clean result closes the submitted form and keeps an optimistic choice marked until the new view; an
 *   error reverts the choice (an open form stays and shows it); form errors keep the form open with them (a choice it
 *   carries reverts). [busyActionId] leaving the action settles the same way as a fallback; a host that sets and clears
 *   it within one frame settles only through the token.
 * - [busy] disables everything; [busyActionId] too, and spins that action's key. [error] shows at the card's foot.
 * - People and entries name users through [resolveUser]; without an answer the avatar draws initials and the name is the
 *   id's last 4 characters. "See all" (entries with more) calls [onOpenDetail]; the host opens [PluginDetailSheet]. A
 *   view with a detail that no entries block offers gets a quiet text key beside its actions (or in its header)
 *   (not embedded, and only with [onOpenDetail]), disabled while busy.
 * - Badges (an entry's or a row's `badge`) draw as the kit tag in their tone: an entry reads number, avatar, name, "me",
 *   badge, text; a row leads its first line with it.
 * - Rows (a plugin page's list): one item per key — the badge and the first cell, the other cells joined with " · ", the
 *   row's action keys — whose actions emit `onAction(id, PluginActionPayload(row = …))` after their confirm and form.
 * - Time is formatted in the device zone (`pluginViewDateTimeFormat`); a countdown redraws every second under an hour and
 *   every minute otherwise.
 * - Protocol v2 (spec/plugin-view-vectors.json rules.menuActions, entriesGrouped, unavailableReason, shell): the view's
 *   `menuActions` open from a ⋯ key at the end of the title row (an embedded view draws them as keys after its
 *   actions) and run exactly like a key — confirm, then form, then the action. A grouped entries block puts a header row
 *   ("火锅 · 3 票 · 38%") before each group and tags the [viewerId]'s row "me". `unavailableReason` adds its line under
 *   the title, led by [displayName]; a read-only copy (`unbound_copy`) keeps its content, acts on nothing and closes with
 *   its own line.
 * - The shell is the message's card surface: the timeline draws no bubble around it. A quoted reply goes in the shell's
 *   [quote] slot, above the title row (a card message row passes its quote by itself).
 */
@Composable
fun PluginView(
    view: PluginViewModel,
    icon: String? = null,
    busy: Boolean = false,
    busyActionId: String? = null,
    error: String? = null,
    embedded: Boolean = false,
    /** Where the view sits: none, the bottom sheet's insets ([PluginForm]'s), or those without the bottom one. */
    inset: PluginViewInset = PluginViewInset.None,
    resolveUser: (suspend (String) -> PluginUser?)? = null,
    members: List<PluginMember> = emptyList(),
    formErrors: List<PluginFormError> = emptyList(),
    /** The host's settle signal: incremented once per finished action, after that result's [error] / [formErrors]. */
    settleToken: Int = 0,
    /** The card envelope's displayName (the plugin's name), leading the unavailable reason line. */
    displayName: String? = null,
    /** The viewer's user id: entries of that user carry the "me" tag. */
    viewerId: String? = null,
    /** A quoted reply drawn inside the shell, above the title row; a card message row passes its own. */
    quote: (@Composable () -> Unit)? = LocalFlareCardQuote.current,
    actionLayout: PluginViewActionLayout = PluginViewActionLayout.Inline,
    /** Hide only the outer banner; the error still settles the form and remains visible in an active form. */
    showError: Boolean = true,
    labelRows: Boolean = false,
    inlineFormActionId: String? = null,
    /** Optional heading before an eligible inline form, using the primary pane width only when metadata is nonblank. */
    inlineFormTitle: String? = null,
    /** Optional supporting text below the inline form heading; blank metadata preserves the existing form layout. */
    inlineFormDescription: String? = null,
    fileStates: Map<String, PluginFileState> = emptyMap(),
    onFileAction: ((PluginFileAction) -> Unit)? = null,
    onAction: ((String, PluginActionPayload) -> Unit)? = null,
    membersLoading: Boolean = false,
    membersError: String? = null,
    onMemberSearch: ((String) -> Unit)? = null,
    onMembersRetry: (() -> Unit)? = null,
    membersRevision: Int = 0,
    onInteractionChanged: ((Boolean) -> Unit)? = null,
    onOpenDetail: (() -> Unit)? = null,
    /** `update.plugin_upgrade_status` for `view.minBuild`, on an upgrade-required view ([FlarePluginUpgradeNotice]). */
    upgradeStatus: PluginUpgradeStatus? = null,
    /** The update flow is opening. */
    upgradeBusy: Boolean = false,
    /** Opens the update flow; without it the notice shows only its copy. */
    onUpdate: (() -> Unit)? = null,
    /** The address of an image block's picture (a package asset or a private upload); null: none. Never in the view. */
    resolveImage: (suspend (PluginImageSource) -> String?)? = null,
    /** A QR block's refresh key: the host runs the query and passes back a view with the fresh code. */
    onQrRefresh: ((PluginQrRefresh) -> Unit)? = null,
    /** Location inputs: the host's fix, a running locate or a failure, by input id. */
    locationStates: Map<String, PluginLocationState> = emptyMap(),
    /** A location input's locate or clear key: the host runs the page's locationOnce action into the input. */
    onLocationAction: ((PluginLocationAction) -> Unit)? = null,
    /** What the host has for each protected media item, by item id (the read's https grant address). */
    protectedMedia: Map<String, PluginProtectedMediaState> = emptyMap(),
    /** A protected media read: the host runs and audits it, then fills [protectedMedia] ([FlarePluginProtectedMedia.url]). */
    onProtectedMediaRead: ((PluginProtectedMediaRead) -> Unit)? = null,
    /** The host is offline: every action waits (not hidden) and the primary says it is available online (R8). */
    offline: Boolean = false,
    /** A result view's done key (R7). */
    onDone: (() -> Unit)? = null,
    /**
     * A row drawn first in the [PluginViewActionLayout.Groups] layout's first untitled card, above its actions (the
     * account view's "账户信息 ›", W-06); with no such card it gets a card of its own, first.
     */
    listLead: (@Composable () -> Unit)? = null,
) = PluginViewContent(
    view = view, icon = icon, busy = busy, busyActionId = busyActionId, error = error, embedded = embedded, inset = inset,
    resolveUser = resolveUser, members = members, membersLoading = membersLoading, membersError = membersError, onMemberSearch = onMemberSearch, onMembersRetry = onMembersRetry, membersRevision = membersRevision,  formErrors = formErrors, settleToken = settleToken, displayName = displayName,
    viewerId = viewerId, quote = quote, onAction = onAction, onOpenDetail = onOpenDetail, list = null, actionLayout = actionLayout, showError = showError, labelRows = labelRows, inlineFormActionId = inlineFormActionId, inlineFormTitle = inlineFormTitle, inlineFormDescription = inlineFormDescription,
    fileStates = fileStates, onFileAction = onFileAction, onInteractionChanged = onInteractionChanged,
    upgradeStatus = upgradeStatus, upgradeBusy = upgradeBusy, onUpdate = onUpdate, resolveImage = resolveImage, onQrRefresh = onQrRefresh,
    locationStates = locationStates, onLocationAction = onLocationAction, protectedMedia = protectedMedia, onProtectedMediaRead = onProtectedMediaRead,
    offline = offline, onDone = onDone, listLead = listLead,
)

/** [PluginView]; with [list] the view's parts are items of a lazy list (a plugin page) instead of a column. */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class, androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
internal fun PluginViewContent(
    view: PluginViewModel,
    icon: String?,
    busy: Boolean,
    busyActionId: String?,
    error: String?,
    embedded: Boolean,
    inset: PluginViewInset,
    resolveUser: (suspend (String) -> PluginUser?)?,
    members: List<PluginMember>,
    formErrors: List<PluginFormError>,
    settleToken: Int,
    displayName: String?,
    viewerId: String?,
    quote: (@Composable () -> Unit)?,
    onAction: ((String, PluginActionPayload) -> Unit)?,
    onOpenDetail: (() -> Unit)?,
    list: PluginViewList?,
    actionLayout: PluginViewActionLayout = PluginViewActionLayout.Inline,
    showError: Boolean = true,
    labelRows: Boolean = false,
    inlineFormActionId: String? = null,
    inlineFormTitle: String? = null,
    inlineFormDescription: String? = null,
    fileStates: Map<String, PluginFileState> = emptyMap(),
    onFileAction: ((PluginFileAction) -> Unit)? = null,
    membersLoading: Boolean = false,
    membersError: String? = null,
    onMemberSearch: ((String) -> Unit)? = null,
    onMembersRetry: (() -> Unit)? = null,
    membersRevision: Int = 0,
    encodeQr: (suspend (String) -> String)? = null,
    qrReceivedAtNanos: Long? = null,
    onInteractionChanged: ((Boolean) -> Unit)? = null,
    upgradeStatus: PluginUpgradeStatus? = null,
    upgradeBusy: Boolean = false,
    onUpdate: (() -> Unit)? = null,
    resolveImage: (suspend (PluginImageSource) -> String?)? = null,
    onQrRefresh: ((PluginQrRefresh) -> Unit)? = null,
    /** Location inputs: the host's fix, a running locate or a failure, by input id. */
    locationStates: Map<String, PluginLocationState> = emptyMap(),
    /** A location input's locate or clear key: the host runs the page's locationOnce action into the input. */
    onLocationAction: ((PluginLocationAction) -> Unit)? = null,
    /** What the host has for each protected media item, by item id (the read's https grant address). */
    protectedMedia: Map<String, PluginProtectedMediaState> = emptyMap(),
    /** A protected media read: the host runs and audits it, then fills [protectedMedia] ([FlarePluginProtectedMedia.url]). */
    onProtectedMediaRead: ((PluginProtectedMediaRead) -> Unit)? = null,
    /** The host is offline: every action waits (not hidden) and the primary says it is available online (R8). */
    offline: Boolean = false,
    /** A result page's done key (R7). */
    onDone: (() -> Unit)? = null,
    /** A page header key's run ([PluginViewActionLayout.Page]). */
    externalRun: PluginExternalRun? = null,
    /** An action this view ran settled with no error and no form errors (R4: the page reads itself again). */
    onSettled: (() -> Unit)? = null,
    /** The view is the one shown (R4: only then does a clean settle call [onSettled]). */
    visible: Boolean = true,
    /** A page filter is applied: an empty rows block says so and offers to clear the filters (5.8). */
    onClearFilters: (() -> Unit)? = null,
    /** [PluginView]'s list lead. */
    listLead: (@Composable () -> Unit)? = null,
) {
    // A read-only copy acts on nothing, whatever the host passed.
    val onAction = onAction.takeUnless { PluginViewFormat.readOnly(view) }
    val onOpenDetail = onOpenDetail.takeUnless { offline || PluginViewFormat.readOnly(view) }
    val colors = flareColors()
    val strings = flareStrings()
    val context = androidx.compose.ui.platform.LocalContext.current
    var menuOpen by remember { mutableStateOf(false) }
    // R2: a plugin page places its actions by role and archetype; a card puts its primaries first, three keys, the
    // rest in its ⋯ menu (R2.4). Other embedded uses (a detail sheet, the account renderer) keep the layout they ask.
    val pageLayout = embedded && actionLayout == PluginViewActionLayout.Page
    val cardFooter = !embedded && actionLayout == PluginViewActionLayout.Inline
    val bound = remember(view) { pluginBoundInputs(view) }
    val inlineAction = pluginInlineFormAction(view, inlineFormActionId, onAction != null)
    val plan = if (pageLayout && view.available) pluginPagePlan(view, inlineAction?.id) else null
    val cardPlaces = if (cardFooter && view.available && !PluginViewFormat.readOnly(view)) pluginActionPlaces(view, embedded = false) else null
    val warnScope = LocalPluginWarnScope.current.orEmpty()
    if (view.available && pluginDedupeActions(if (embedded) view.actions + view.menuActions else view.actions).second) {
        PluginDevWarnings.warn(context, "dupe:$warnScope:${view.title}", "Plugin view \"${view.title}\" ($warnScope) declares visible actions with one label; the first is drawn")
    }
    val menuActions = cardPlaces?.menu ?: PluginViewFormat.menuActions(view)
    val reasonLine = PluginViewFormat.reasonLine(view, displayName, strings)
    // Reset synchronously when a card or its viewer changes, before any new control can see the old draft.
    val choices = remember(view, viewerId, list?.page, list?.data, onAction != null) { mutableStateOf(PluginChoicesInteraction()) }
    var interaction by choices
    var users by remember { mutableStateOf<Map<String, PluginUser>>(emptyMap()) }
    var confirming by remember(choices) { mutableStateOf<PluginActionRun?>(null) }
    var formRun by remember { mutableStateOf<PluginActionRun?>(null) }
    // A page action's native target handed to the form holding its `into` input.
    var nativeRequest by remember { mutableStateOf<PluginNativeIntoRequest?>(null) }
    var formSubmitted by remember { mutableStateOf(false) }
    // A native request belongs to the form it was handed to: a form opened later starts without it.
    LaunchedEffect(formRun == null) { if (formRun == null) nativeRequest = null }
    // The inline form's submit drawn as a place key (the task bar): a tap asks the form to submit itself.
    var inlineSubmitToken by remember(inlineAction?.id) { mutableStateOf(0) }
    var inlineSubmitState by remember(inlineAction?.id) { mutableStateOf(PluginFormSubmitState()) }
    var pageFormSubmitToken by remember { mutableStateOf(0) }
    var pageFormSubmitState by remember { mutableStateOf(PluginFormSubmitState()) }
    // R4: an action this view handed over; its clean settle asks the page to read itself again.
    var ran by remember { mutableStateOf(false) }
    // R8: a failure banner the viewer closed stays closed for that failure.
    var dismissedError by remember { mutableStateOf<String?>(null) }
    SideEffect { onInteractionChanged?.invoke(confirming != null || formRun != null || inlineAction != null || menuOpen) }
    var inlineForm by remember(inlineAction?.id) { mutableStateOf(PluginInlineFormState()) }
    // The rows action last handed over, as (action id, row key): only that row's key spins while the action runs.
    var rowRun by remember { mutableStateOf<Pair<String, String>?>(null) }
    val pending = busy || busyActionId != null || inlineForm.pending
    val locked = pending || PluginViewFormat.readOnly(view) || offline
    val failure = error?.takeIf { it.isNotEmpty() }
    val formPending = formRun?.let { busy || busyActionId == it.action.id } ?: false
    val emitAction by rememberUpdatedState(onAction)
    // A queued click can outlive the sheet that produced it. Check the current owner and lock again at dispatch.
    val activeChoices by rememberUpdatedState(choices.takeUnless { locked || onAction == null })
    val lifetime = rememberCoroutineScope()
    fun canDispatch() = lifetime.isActive && activeChoices === choices
    // Rows write their times against the moment the view arrived (the year shows only outside the current one), on the
    // server's clock like every other plugin time (spec/server-clock-vectors.json).
    val nowMs = remember(view) { FlareServerClock.nowMs() }

    // The host's signals compared whole, so an error set in the same frame as the settle is read: a failure reverts the
    // optimistic choice; a settle closes the submitted form unless it came back with errors.
    PluginOnChange(PluginHostSignal(busy, busyActionId, error, formErrors, settleToken)) { old, new ->
        interaction = interaction.hostChanged(old, new)
        inlineAction?.let { inlineForm = inlineForm.settle(old, new, it.id) }
        if (ran && new.settleToken != old.settleToken) {
            if (pluginSettledRefresh(ran, old, new, visible)) onSettled?.invoke()
            ran = false
        }
        val request = formRun
        if (request != null && formSubmitted && pluginFormSettle(old, new, request.action.id) == PluginFormSettle.Close) {
            formRun = null
            formSubmitted = false
        }
    }
    val ids = PluginViewFormat.userIds(view)
    LaunchedEffect(ids, resolveUser) {
        val resolve = resolveUser ?: return@LaunchedEffect
        val found = pluginResolvedUsers(ids, users, resolve)
        if (found.isNotEmpty()) users = users + found
    }

    fun emit(request: PluginActionRun, payload: PluginActionPayload) {
        if (!lifetime.isActive) return
        val selection = payload.selection
        if (request.block != null && selection != null) {
            if (request.action.id == "rsvp" && view.replyDeadline()?.let { FlareServerClock.nowMs() >= it } == true) return
            if (!canDispatch() || interaction.pending?.block == request.block) return
            interaction = interaction.submitted(request.block, request.action.id, selection)
        }
        payload.row?.let { rowRun = request.action.id to it.key }
        ran = true
        emitAction?.invoke(request.action.id, payload)
    }

    fun advance(step: PluginActionStep) {
        when (step) {
            is PluginActionStep.Confirm -> confirming = step.run
            is PluginActionStep.Form -> {
                formSubmitted = false
                formRun = step.run
            }
            is PluginActionStep.Emit -> emit(step.run, step.payload)
        }
    }

    /** Confirm, then collect the form, then hand the action over. */
    fun run(action: PluginViewAction, payload: PluginActionPayload, block: Int? = null) {
        // R2.5: an action that says why it cannot run now does not run.
        if (!canDispatch() || action.disabledReason != null) return
        // A native target writing `into` an input of a form on this view (the inline form or the open form sheet)
        // runs through that input's own key, so the host's answer is written into the form's current scope.
        val target = action.target
        if (payload.row == null && target != null) {
            fun accepts(form: PluginViewAction) = view.formInputs(form).any { input ->
                when (pluginNativeIntoKey(target, input)) {
                    "file" -> onFileAction != null
                    "location" -> onLocationAction != null
                    else -> false
                }
            }
            if (listOfNotNull(inlineAction, formRun?.action).any(::accepts)) {
                nativeRequest = PluginNativeIntoRequest(target)
                return
            }
            // Open the form owning the input before asking it to run the target.
            val holder = if (formRun == null) view.actions.firstOrNull { it.id != action.id && accepts(it) } else null
            if (holder != null) {
                nativeRequest = PluginNativeIntoRequest(target)
                advance(PluginActionRun(holder, PluginActionPayload.Empty, block).start())
                return
            }
        }
        advance(PluginActionRun(action, payload, block).start())
    }

    val keys = when {
        plan != null || PluginViewFormat.readOnly(view) -> emptyList()
        cardPlaces != null -> cardPlaces.footer.filter { it.id != inlineAction?.id }
        else -> PluginViewFormat.keys(view, embedded).filter { it.id != inlineAction?.id }
    }
    val detailKey = PluginViewFormat.detailKey(view, embedded, onOpenDetail != null, busy, busyActionId)
    // The body a page draws: a result's fields go into the result view, a status card takes what it says itself.
    val statusCardParts = if (plan?.statusCard == true) pluginStatusCardParts(view, strings) else null
    val bodyView = when {
        plan?.result != null -> view.copy(fields = emptyList(), blocks = view.blocks.filterNot { it is PluginResultBlock })
        statusCardParts != null -> statusCardParts.rest
        else -> view
    }
    val pageFailure = failure.takeIf { pageLayout && showError && it != dismissedError }
    val parts = pluginViewParts(bodyView, embedded, quote != null, reasonLine, keys, detailKey,
        failure.takeIf { showError && inlineAction == null && !pageLayout }, strings, nowMs).toMutableList().apply {
        if (inlineAction != null) {
            val footer = indexOfFirst { it is PluginViewPart.Keys || it is PluginViewPart.Error }
            add(if (footer < 0) size else footer, PluginViewPart.InlineForm)
        }
        // R2.1: the overview's quick keys close the card that holds its hero or stats.
        if (plan != null && plan.places.quick.isNotEmpty()) {
            val head = indexOfFirst { part ->
                part is PluginViewPart.Block && (part.block is PluginHeroBlock || part.block is PluginStatsBlock ||
                    (part.block is PluginSectionBlock && part.block.blocks.any { it is PluginHeroBlock || it is PluginStatsBlock }))
            }
            add(head + 1, PluginViewPart.Quick)
        }
    }
        .filterNot { it is PluginViewPart.DetailKey }
    val phone = flareCompactOverlays()
    val offlineCaption = strings.pluginViewAvailableOnline.takeIf { offline }
    /** A place key: the inline form's action submits that form; any other runs (confirm, form, then the action). */
    val runPlace: (PluginViewAction) -> Unit = { action ->
        if (inlineAction != null && action.id == inlineAction.id) { if (!locked) inlineSubmitToken++ }
        else run(action, PluginActionPayload.Empty)
    }
    PluginOnChange(externalRun) { _, request ->
        if (request != null) (view.actions + view.menuActions).firstOrNull { it.id == request.actionId }?.let(runPlace)
    }
    val detail: @Composable () -> Unit = {
        // R5: 13 secondary text and chevron-right 16, a target of at least 44.
        Button(label = strings.pluginViewDetail, variant = FlareButtonVariant.Quiet, size = FlareControlSize.Sm,
            disabled = detailKey != true, appearance = FlareButtonAppearance.Text, onClick = onOpenDetail, maintainTouchTarget = true) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs)) {
                Text(strings.pluginViewDetail, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
                FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.textSecondary)
            }
        }
    }
    val formTitle = pluginInlineFormHeading(inlineFormTitle)
    val formDescription = pluginInlineFormHeading(inlineFormDescription)

    /** One block: a top-level one at its position, or a section's child at [PluginView]'s child position. */
    @Composable
    fun drawBlock(index: Int, block: PluginBlock) {
        when (block) {
            is PluginTextBlock -> PluginTextBlockView(block)
            is PluginFieldsBlock -> PluginFieldList(block.fields, view.title)
            is PluginChoicesBlock -> PluginChoicesBlockView(
                index, block, choices, locked = pending || onAction == null,
                offline = offline && onAction != null, busyActionId = busyActionId,
                summarize = view.summarizeChoices,
                replyDeadline = if (!block.multiple && block.action?.id == "rsvp") view.replyDeadline() else null,
            ) { action, selection -> run(action, PluginActionPayload(selection = selection), index) }
            is PluginEntriesBlock -> PluginEntriesBlockView(block, users, viewerId, onOpenDetail)
            is PluginPeopleBlock -> PluginPeopleBlockView(block, users)
            is PluginStatusBlock -> PluginStatusBlockView(block, view.title)
            is PluginProgressBlock -> PluginProgressBlockView(block)
            is PluginTimeBlock -> PluginTimeBlockView(block)
            is PluginDividerBlock -> Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderSecondary))
            // R1: a section's info note is its caption (a section child's position is pluginSectionChildIndex's).
            is PluginNoteBlock -> PluginNoteBlockView(block, inSection = index >= 1000)
            is PluginSectionBlock -> PluginSectionBlockView(block) { child, item -> drawBlock(pluginSectionChildIndex(index, child), item) }
            is PluginStatsBlock -> PluginStatsBlockView(block)
            is PluginChartBlock -> PluginChartBlockView(block)
            is PluginImageBlock -> PluginImageBlockView(block, resolveImage)
            is PluginQrBlock -> PluginQrBlockView(block, onQrRefresh.takeUnless { PluginViewFormat.readOnly(view) }, locked)
            is PluginHeroBlock -> PluginHeroBlockView(block, busyActionId, locked,
                if (onAction == null) null else ({ action: PluginViewAction -> run(action, PluginActionPayload.Empty) }))
            is PluginStepsBlock -> PluginStepsBlockView(block)
            is PluginBannerBlock -> PluginBannerBlockView(block, locked,
                if (onAction == null) null else ({ action: PluginViewAction -> run(action, PluginActionPayload.Empty) }))
            is PluginTimelineBlock -> PluginTimelineBlockView(block)
            is PluginProtectedMediaBlock -> PluginProtectedMediaBlockView(block, protectedMedia, locked,
                onProtectedMediaRead.takeUnless { PluginViewFormat.readOnly(view) })
            // Rows are drawn row by row (PluginViewPart.Row).
            is PluginRowsBlock -> Unit
            else -> Unit
        }
    }

    val drawPart: @Composable (PluginViewPart) -> Unit = { part ->
        when (part) {
            PluginViewPart.InlineForm -> inlineAction?.let { action -> key(action.id, inlineForm.revision) {
                // R6: a page's own form is a column of component.formColumnWidth at the start.
                Column(Modifier.then(when {
                    pageLayout -> Modifier.widthIn(max = FlareSizes.componentFormColumnWidth)
                    formTitle != null || formDescription != null -> Modifier.widthIn(max = FlareSizes.primaryPaneMaxWidth)
                    else -> Modifier
                }).fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
                    formTitle?.let {
                        Text(it, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg, fontWeight = FontWeight.SemiBold, modifier = Modifier.semantics { heading() })
                    }
                    formDescription?.let {
                        Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
                    }
                PluginForm(inputs = pluginFormFields(view, action, bound), errors = if (inlineForm.submitted) formErrors else emptyList(),
                    editText = action.editText,
                    submitLabel = action.label, busy = locked, error = failure.takeUnless { pageLayout }, members = members, membersLoading = membersLoading, membersError = membersError, onMemberSearch = onMemberSearch, onMembersRetry = onMembersRetry, membersRevision = membersRevision,  embedded = true,
                    hideSubmit = plan != null && plan.places.all.any { it.id == action.id },
                    submitToken = inlineSubmitToken, onSubmitState = { inlineSubmitState = it },
                    fileStates = fileStates, onFileAction = onFileAction,
                    locationStates = locationStates, onLocationAction = onLocationAction,
                    nativeRequest = nativeRequest,
                    onSubmit = { values ->
                        if (!locked && pluginInlineFormAction(view, action.id, emitAction != null) != null) {
                            val next = inlineForm.begin()
                            if (next != null) { inlineForm = next; advance(PluginActionRun(action, PluginActionPayload.Empty, null).submitted(values)) }
                        }
                    })
                }
            } }
            // The quote slot: a reply's quote sits inside the shell, above the title row; nothing nested inherits it.
            PluginViewPart.Quote -> quote?.invoke()
            // The row spans the card and the title takes what the icon and the ⋯ key leave, so the key sits at the
            // trailing edge whatever the title's length (spec rules.menuActions). Two weights here would split the
            // spare width between the title and a spacer and leave the key in the middle.
            PluginViewPart.TitleRow -> Row(
                Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
            ) {
                if (icon != null && icon in flareIconNames) FlareIcon(icon, size = FlareSizes.iconSizeSm, tint = colors.primaryText)
                // R5: one line, ellipsized; with the row's xs gap its end padding keeps sm before the details key.
                Text(view.title, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.Medium,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f).padding(end = FlareSizes.spacingXs).semantics { heading() })
                if (detailKey != null && pluginCardDetailInHead(keys.size)) detail()
                if (menuActions.isNotEmpty()) {
                    // R5: the ⋯ key is the kit IconButton sm; the row keeps the disc's height, the target reaches past it.
                    Box(Modifier.flareTouchTargetBeyond(FlareSizes.componentIconButtonSideSm)) {
                        IconButton(
                            icon = "more",
                            contentDescription = strings.pluginViewMore,
                            size = FlareControlSize.Sm,
                            disabled = locked || onAction == null,
                            onClick = { menuOpen = true },
                        )
                        ActionMenu(
                            expanded = menuOpen,
                            items = menuActions.map { action ->
                                FlareActionItem(id = action.id, label = action.label, danger = action.style == PluginActionStyle.Danger)
                            },
                            onDismiss = { menuOpen = false },
                            onSelect = { id -> menuActions.firstOrNull { it.id == id }?.let { run(it, PluginActionPayload.Empty) } },
                            label = strings.pluginViewMore,
                        )
                    }
                }
            }
            is PluginViewPart.Line -> Text(
                part.text,
                color = if (part.quiet) colors.textTertiary else colors.textSecondary,
                fontSize = FlareSizes.fontSizeMd,
            )
            is PluginViewPart.Fields -> PluginFieldList(part.fields, view.title)
            PluginViewPart.Quick -> plan?.let { PluginQuickKeys(it.places.quick, phone, busyActionId, locked || onAction == null, offlineCaption, runPlace) }
            is PluginViewPart.Block -> drawBlock(part.index, part.block)
            PluginViewPart.Upgrade -> FlarePluginUpgradeNotice(FlarePluginUpgradeVariant.Card, status = upgradeStatus, busy = upgradeBusy, onUpdate = onUpdate)
            is PluginViewPart.Row -> PluginRowItem(
                block = part.rows,
                row = PluginViewFormat.namedRow(part.row, users),
                divided = !part.first,
                nowMs = nowMs,
                spinning = { action -> busyActionId == action.id && rowRun == (action.id to part.row.key) },
                disabled = locked || onAction == null,
                labelRows = labelRows,
                onRun = { action, bound -> run(action, PluginActionPayload(row = PluginActionRow(part.row.key, bound.input))) },
            )
            // rules.rowsIcon: a records block's empty state carries its icon.
            // 5.8: under a filter the empty state says the filter found nothing and offers to clear it.
            is PluginViewPart.RowsEmpty -> if (plan != null && onClearFilters != null) EmptyState(
                title = strings.pluginViewFilterEmpty, icon = (view.blocks.getOrNull(part.index) as? PluginRowsBlock)?.icon ?: "clock", compact = true,
                actions = { Button(label = strings.pluginViewClearFilter, variant = FlareButtonVariant.Secondary, size = FlareControlSize.Sm,
                    maintainTouchTarget = true, onClick = onClearFilters) },
            ) else if (plan != null) PluginBlockEmpty(part.text, (view.blocks.getOrNull(part.index) as? PluginRowsBlock)?.icon ?: "clock", plan.emptyCreate, busyActionId,
                locked || onAction == null, runPlace)
                else Text(part.text, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd)
            is PluginViewPart.RowDay -> Text(
                part.text, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.SemiBold,
                modifier = Modifier.fillMaxWidth().semantics { heading() },
            )
            is PluginViewPart.Keys -> PluginViewKeys(
                part.actions, actionLayout, embedded, cardFooter, phone, busyActionId,
                disabled = locked || onAction == null, listLead = listLead,
                detail = detail.takeIf { detailKey != null },
            ) { action -> run(action, PluginActionPayload.Empty) }
            // Detail is drawn beside the action keys, or in the header without actions.
            is PluginViewPart.DetailKey -> Unit
            is PluginViewPart.Error -> if (showError) StatusBanner(text = part.text, tone = FlareStatusTone.Danger)
        }
    }

    // A scan code page (`flare.qr`): the code goes above the plain view, which keeps its fields, blocks and actions.
    val qrProps = pluginQrPresentationProps(view)
    if (hasResolvedPresentation(view)) {
        val content: @Composable () -> Unit = {
            // The packet draws its quote inside the envelope and owns the same width as the copy caption.
            androidx.compose.runtime.CompositionLocalProvider(LocalFlareCardQuote provides quote) {
                ResolvedPresentation(
                    view, busy = pending, offline = offline, error = failure,
                    onRequest = if (onAction == null) null else ({ id ->
                        view.actions.firstOrNull { it.id == id }?.let { run(it, PluginActionPayload.Empty) }
                    }),
                )
            }
            if (PluginViewFormat.readOnly(view) && reasonLine != null) {
                Text(
                    reasonLine, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd,
                    modifier = Modifier.widthIn(max = FlareSizes.componentRedPacketCardWidth),
                )
            }
        }
        // In a thread the card keeps its own width, so the message row can put the sender's own card on its side (Vue).
        if (list == null) Column(Modifier.then(if (embedded) Modifier.fillMaxWidth() else Modifier).padding(pluginViewInsetPadding(inset))) { content() }
        else LazyColumn(Modifier.fillMaxSize(), state = list.state, contentPadding = list.contentPadding) {
            list.header(this)
            item(key = "presentation") { content() }
            list.footer(this)
        }
    } else if (list == null) {
        val shape = RoundedCornerShape(FlareSizes.radiusLg)
        // Every state takes the inset; a card shell kept in a sheet takes it around the shell.
        val shell = if (embedded) Modifier.then(if (actionLayout == PluginViewActionLayout.Compact) Modifier else Modifier.fillMaxWidth()).padding(pluginViewInsetPadding(inset)) else Modifier
            .padding(pluginViewInsetPadding(inset))
            .widthIn(max = FlareSizes.componentRichCardWidth)
            .fillMaxWidth()
            .clip(shape)
            .background(colors.bgPrimary)
            .border(1.dp, colors.borderSecondary.copy(alpha = colors.borderSecondary.alpha * 0.6f), shape)
            .padding(FlareSizes.spacingMd)
        Column(shell) {
            qrProps?.let { props ->
                Box(Modifier.fillMaxWidth().padding(bottom = FlareSizes.spacingMd)) { PluginQrPresentation(props, qrReceivedAtNanos, encodeQr) }
            }
            parts.forEachIndexed { i, part ->
                key(part.key) {
                    Box(Modifier.then(if (actionLayout == PluginViewActionLayout.Compact) Modifier else Modifier.fillMaxWidth()).padding(top = pluginPartGap(parts.getOrNull(i - 1), part, page = embedded))) { drawPart(part) }
                }
            }
        }
    } else {
        val places = plan?.places
        val resultActions = plan?.resultActions.orEmpty()
        val actionsOff = locked || onAction == null
        // R2.2: a phone task pins its primary over the navigation bar; a wide window keeps it after the body.
        val pinned = places != null && places.archetype == PluginPageArchetype.Task && phone && (places.bar.isNotEmpty() || places.barSecondary.isNotEmpty())
        val formKey = inlineAction?.id
        Column(Modifier.fillMaxSize()) {
        LazyColumn(Modifier.weight(1f).fillMaxWidth(), state = list.state, contentPadding = list.contentPadding) {
            list.header(this)
            // R8: an action's failure at the top, with a close key.
            pageFailure?.let { text ->
                item(key = "page:action-error") {
                    Box(Modifier.fillMaxWidth().padding(bottom = FlareSizes.spacingMd)) {
                        StatusBanner(text = text, tone = FlareStatusTone.Danger, dismissible = true, onDismiss = { dismissedError = text })
                    }
                }
            }
            plan?.result?.let { result ->
                item(key = "page:result") {
                    Box(Modifier.fillMaxWidth().padding(vertical = FlareSizes.spacingLg), contentAlignment = Alignment.TopCenter) {
                        FlareResultView(
                            title = if (result.unmapped) strings.pluginViewUnknownStatus else result.title,
                            tone = if (result.unmapped) PluginTone.Neutral else result.tone,
                            unknown = result.unmapped,
                            amount = result.amount?.let { PluginFormatRules.text(it, result.format, strings) },
                            description = result.description,
                            details = view.fields,
                            // R7: a phone pins done to the bottom (below); a wide window keeps it under the result.
                            onDone = onDone.takeUnless { phone },
                            actions = if (resultActions.isEmpty()) null else ({
                                resultActions.forEach { action ->
                                    Button(label = action.label, variant = if (action.style == PluginActionStyle.Danger) FlareButtonVariant.Danger else FlareButtonVariant.Secondary,
                                        size = FlareControlSize.Lg, block = true, loading = busyActionId == action.id,
                                        disabled = actionsOff && busyActionId != action.id, onClick = { runPlace(action) })
                                }
                            }),
                        )
                    }
                }
            }
            // 6.1: a banner that asks for something (a journal's resolve) stands above the status card.
            val ahead = if (statusCardParts == null) emptyList() else parts.filter { it is PluginViewPart.Block && it.block is PluginBannerBlock && it.block.action != null }
            ahead.forEach { part ->
                item(key = part.key) { Box(Modifier.fillMaxWidth().padding(bottom = FlareSizes.spacingLg)) { drawPart(part) } }
            }
            statusCardParts?.let { card ->
                item(key = "page:status-card") {
                    Box(Modifier.fillMaxWidth().padding(bottom = FlareSizes.spacingLg)) {
                        PluginStatusCard(card, plan?.statusCardKey, busyActionId, actionsOff, offlineCaption, runPlace)
                    }
                }
            }
            qrProps?.let { props ->
                item(key = "presentation.qr") {
                    Box(Modifier.fillMaxWidth().padding(bottom = FlareSizes.spacingMd)) { PluginQrPresentation(props, qrReceivedAtNanos, encodeQr) }
                }
            }
            // Keys come from the parts, whose rows are each drawn once: a lazy list rejects a repeated key. A day heading
            // over rows sticks while its rows scroll under it (5.8).
            // R2.1: the overview card (its hero or stats and the quick keys) is a card of its own; the rest is the next one.
            val body = parts - ahead.toSet()
            val cardEnd = body.indexOfFirst { it is PluginViewPart.Quick }
            body.forEachIndexed { i, part ->
                val opens = i == 0 || i == cardEnd + 1 && cardEnd >= 0
                val panel = Modifier.fillMaxWidth().then(if (i == cardEnd + 1 && cardEnd >= 0) Modifier.padding(top = FlareSizes.spacingLg) else Modifier)
                    .pluginPanel(colors.bgPrimary, opens, i == body.lastIndex || i == cardEnd, pluginPartGap(body.getOrNull(i - 1), part))
                if (part is PluginViewPart.RowDay) stickyHeader(key = part.key) { Box(panel) { drawPart(part) } }
                else item(key = part.key) { Box(panel) { drawPart(part) } }
            }
            if (places != null) {
                val gap = Modifier.fillMaxWidth().padding(top = FlareSizes.spacingLg)
                if (places.archetype == PluginPageArchetype.Task && !pinned && (places.bar.isNotEmpty() || places.barSecondary.isNotEmpty())) item(key = "page:task-keys") {
                    Box(Modifier.fillMaxWidth().padding(top = FlareSizes.spacing2xl)) {
                        PluginKeyRow(places.bar, places.barSecondary, busyActionId, actionsOff,
                            inlineSubmitState.caption.takeIf { formKey != null && places.bar.any { it.id == formKey } } ?: offlineCaption, runPlace)
                    }
                }
                if (places.commands.isNotEmpty()) item(key = "page:commands") {
                    Box(gap) { PluginKeyRow(emptyList(), places.commands, busyActionId, actionsOff,
                        offlineCaption.takeIf { places.commands.any { it.style == PluginActionStyle.Primary } }, runPlace) }
                }
                places.list.forEachIndexed { index, group ->
                    item(key = "page:list:$index") {
                        Box(gap) { PluginActionListCard(pluginActionListTitle(group.group, strings), group.actions, actionsOff, runPlace, busyActionId) }
                    }
                }
                if (places.more.isNotEmpty()) item(key = "page:more") {
                    Box(gap) { PluginActionListCard(strings.pluginViewMore, places.more, actionsOff, runPlace, busyActionId) }
                }
                if (places.danger.isNotEmpty()) item(key = "page:danger") {
                    Box(Modifier.fillMaxWidth().padding(top = FlareSizes.spacing2xl)) { PluginDangerCard(places.danger, actionsOff, runPlace) }
                }
            }
            list.footer(this)
        }
        if (plan?.result != null && phone && onDone != null) FlareResultDoneBar(onDone)
        if (pinned) {
            val primary = places.bar.firstOrNull()
            val isForm = primary != null && primary.id == formKey
            PluginTaskBar(primary, places.barSecondary, busyActionId, actionsOff,
                primaryDisabled = isForm && !inlineSubmitState.enabled,
                caption = (if (isForm) inlineSubmitState.caption else null) ?: offlineCaption,
                onRun = runPlace)
        }
        }
    }

    confirming?.let { request ->
        DangerConfirm(
            title = request.action.label, description = request.action.confirm.orEmpty(), target = "",
            confirmText = request.action.label,
            error = offlineCaption,
            onConfirm = if (locked || onAction == null) null else ({
                if (canDispatch() && confirming === request) {
                    confirming = null
                    advance(request.confirmed())
                }
            }),
            onCancel = { confirming = null },
        )
    }
    formRun?.let { request ->
        val fields = pluginFormFields(view, request.action, bound)
        val close = { if (!formPending) { formRun = null; formSubmitted = false } }
        // R6: a short plain form is a sheet; a long one, or one with files, documents or members, a whole page.
        if (pluginFormPlacement(fields, inline = false) == PluginFormPlacement.Page) PluginPageForm(
            title = request.action.label, submitLabel = request.action.label, pending = formPending,
            submitState = pageFormSubmitState, onClose = close, onSubmit = { pageFormSubmitToken++ },
        ) {
            PluginForm(
                inputs = fields,
                editText = request.action.editText,
                errors = if (formSubmitted) formErrors else emptyList(),
                busy = formPending,
                error = if (formSubmitted) failure else null,
                members = members, membersLoading = membersLoading, membersError = membersError, onMemberSearch = onMemberSearch, onMembersRetry = onMembersRetry, membersRevision = membersRevision,
                fileStates = fileStates, onFileAction = onFileAction,
                locationStates = locationStates, onLocationAction = onLocationAction,
                nativeRequest = nativeRequest,
                hideSubmit = true, submitToken = pageFormSubmitToken, onSubmitState = { pageFormSubmitState = it },
                onSubmit = { values -> formSubmitted = true; advance(request.submitted(values)) },
            )
        } else BottomSheet(
            onClose = close,
            title = request.action.label,
            dismissible = !formPending,
        ) {
            Column(Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())) {
                PluginForm(
                    inputs = fields,
                    editText = request.action.editText,
                    errors = if (formSubmitted) formErrors else emptyList(),
                    busy = formPending,
                    error = if (formSubmitted) failure else null,
                    members = members, membersLoading = membersLoading, membersError = membersError, onMemberSearch = onMemberSearch, onMembersRetry = onMembersRetry, membersRevision = membersRevision,
                    fileStates = fileStates, onFileAction = onFileAction,
                    locationStates = locationStates, onLocationAction = onLocationAction,
                    nativeRequest = nativeRequest,
                    onSubmit = { values -> formSubmitted = true; advance(request.submitted(values)) },
                    onCancel = { if (!formPending) { formRun = null; formSubmitted = false } },
                )
            }
        }
    }
}
