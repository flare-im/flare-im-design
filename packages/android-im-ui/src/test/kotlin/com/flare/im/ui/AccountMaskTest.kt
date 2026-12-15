package com.flare.im.ui

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import kotlin.test.*

class AccountMaskTest {
    private val masked = PluginViewModel(true, "Account", fields = listOf(PluginViewField("Amount", "****")))
    private val verified = masked.copy(fields = listOf(PluginViewField("Amount", "1.23")))

    @Test fun pausedVerificationCannotUndoRemaskOrSettleAnotherRequest() = runBlocking {
        val mask = AccountMask()
        val late = CompletableDeferred<PluginViewModel>()
        val first = async(start = CoroutineStart.UNDISPATCHED) { mask.reveal(masked) { late.await() } }
        assertTrue(mask.verifying)
        mask.reveal(masked) { fail("duplicate verification") }
        mask.hide()
        val fresh = CompletableDeferred<PluginViewModel>()
        val second = async(start = CoroutineStart.UNDISPATCHED) { mask.reveal(masked) { fresh.await() } }
        late.complete(verified)
        first.await()
        assertTrue(mask.verifying)
        assertTrue(mask.hidden)
        fresh.complete(verified)
        second.await()
        assertSame(verified, mask.verified)
        mask.hide()
        assertNull(mask.verified)
        assertEquals("****", masked.fields.single().value)
    }

    @Test fun cancellationUnavailableAndTheReservedActionStayMasked() = runBlocking {
        val mask = AccountMask()
        mask.reveal(masked) { null }
        mask.reveal(masked) { verified.copy(available = false) }
        assertTrue(mask.hidden)
        assertFalse(mask.verifying)
        val action = PluginViewAction(ACCOUNT_REVEAL_BALANCE_ACTION, "Verify")
        val presentation = accountPresentation(masked.copy(actions = listOf(action), menuActions = listOf(action)))
        assertTrue(presentation.services.isEmpty())
        assertTrue(presentation.primary.isEmpty())
    }

    @Test fun productionWalletDocumentsDeriveMaskedAccountAndOfferTheEyeOnly() {
        val pages = setOf("plugin.wallet.page.home", "plugin.wallet.page.wallet")
        val samples = SpecTables.table("wallet-flow-vectors.json").items("cases").filter { it["page"] in pages }
        assertEquals(pages, samples.map { it["page"] }.toSet())
        for (sample in samples) {
            val view = PluginPageViewModel.fromMap(sample.obj("view")!!).view
            assertEquals(FlarePluginPageAppearance.Account, pluginPageAppearance(null, view))
            val document = pluginAccountDocument(view)
            assertEquals("operation", document.actions.single { it.id == ACCOUNT_REVEAL_BALANCE_ACTION }.target?.kind)
            assertTrue(accountPresentation(document).services.none { it.id == ACCOUNT_REVEAL_BALANCE_ACTION })
            assertTrue(document.fields.first().value.none { it.isDigit() })
            assertTrue(accountEntries(document).all { entry -> entry.amount.none { it.isDigit() } })
        }
    }
}
