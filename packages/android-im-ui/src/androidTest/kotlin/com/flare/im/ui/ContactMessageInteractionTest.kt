package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertWidthIsEqualTo
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class ContactMessageInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()
    private val app = FlareAppStrings.forEnglish(false)
    private val card = FlareCardContent("Anna", sourceLabel = app.cardSharedBy("Lee"), userId = "person")

    @Test fun personalCardAndAvatarUseTheirOwnSizesAndTheFooterOpensTheProfile() {
        var target: String? = null
        compose.setContent {
            FlareThemeProvider {
                CompositionLocalProvider(LocalFlareMessageSurface provides FlareMessageSurface.Card) {
                    MessageContentView(content = card, onCardOpen = { target = it })
                }
            }
        }
        val button = compose.onNodeWithText(strings.cardPersonal)
        button.assertHasClickAction().assertWidthIsEqualTo(FlareSizes.componentPersonalCardWidth)
        val name = compose.onNodeWithText(card.title, useUnmergedTree = true).getUnclippedBoundsInRoot()
        val source = compose.onNodeWithText(card.sourceLabel!!, useUnmergedTree = true).getUnclippedBoundsInRoot()
        val footer = compose.onNodeWithText(strings.cardPersonal, useUnmergedTree = true).getUnclippedBoundsInRoot()
        with(compose.density) {
            val inset = name.left.roundToPx() - button.getUnclippedBoundsInRoot().left.roundToPx()
            val gap = FlareSizes.spacingMd.roundToPx()
            assertEquals(FlareSizes.componentPersonalCardAvatarSize.roundToPx(), inset - gap - gap)
        }
        assertTrue(footer.top > source.bottom)
        button.performClick()
        compose.runOnIdle { assertEquals(card.userId, target) }
    }

    @Test fun aGroupFitsANarrowParentAndDoesNotDispatchEitherAction() {
        val narrow = FlareSizes.componentPersonalCardWidth - FlareSizes.spacingLg
        compose.setContent {
            FlareThemeProvider {
                CompositionLocalProvider(LocalFlareMessageSurface provides FlareMessageSurface.Card) {
                    Box(Modifier.width(narrow)) {
                        MessageContentView(
                            content = FlareCardContent("Weekend", kind = FlareCardKind.Group),
                            onCardOpen = { error("profile") }, onMediaAction = { error("media") },
                        )
                    }
                }
            }
        }
        compose.onNodeWithText(strings.cardGroupReadOnly).assertHasNoClickAction().assertWidthIsEqualTo(narrow)
        compose.onNodeWithText(strings.cardPersonal).assertDoesNotExist()
    }

    @Test fun multiSelectKeepsTheLabelButDisablesThePersonalCard() {
        compose.setContent {
            FlareThemeProvider {
                MessageContentView(content = card, onCardOpen = { error("profile") }, selectionMode = true)
            }
        }
        compose.onNodeWithText(strings.cardPersonal).assertHasNoClickAction()
    }

    @Test fun profileContextDoesNotReplaceTheSignatureOrAddActions() {
        val contact = Contact("person", "Anna", signature = "Weekend")
        val lines = listOf(app.cardIsMe, app.cardSharedBy("Lee"))
        compose.setContent { FlareThemeProvider { ContactDetail(contact, contextLines = lines) } }
        compose.onNodeWithText(contact.signature!!).assertIsDisplayed()
        lines.forEach { compose.onNodeWithText(it).assertIsDisplayed() }
        compose.onNodeWithText(strings.sendMessage).assertDoesNotExist()
        compose.onNodeWithText(app.cardAddToContacts).assertDoesNotExist()
    }
}
