package com.flare.im.ui

import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.graphics.vector.VectorPath
import androidx.compose.ui.unit.dp
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue

class StrokeGlyphTest {
    private val names = listOf(
        "back", "search", "more", "phone", "video", "expand", "collapse", "emoji",
        "mention", "mic", "image", "rich-text", "add", "send", "close",
    )

    @Test fun eachChatKeyUsesRoundStrokesThatScaleWithItsBounds() {
        for (name in names) {
            val vector = flareIconVector(name)
            assertEquals(24f, vector.viewportWidth, name)
            assertEquals(24f, vector.viewportHeight, name)
            assertTrue(vector.root.size > 0, name)
            for (node in vector.root) {
                val path = assertIs<VectorPath>(node, name)
                assertNull(path.fill, name)
                assertIs<SolidColor>(path.stroke, name)
                assertEquals(StrokeCap.Round, path.strokeLineCap, name)
                assertEquals(StrokeJoin.Round, path.strokeLineJoin, name)
                for ((phone, size) in listOf(true to 24.dp, false to 20.dp)) {
                    assertEquals(size, controlIconSize(phone))
                    assertEquals(1.75f * size.value / 24f, path.strokeLineWidth * size.value / vector.viewportWidth, name)
                }
            }
        }
    }

    @Test fun registryPathsMatchTheSharedLucideGeometry() {
        val source = FlareJson.parse(File("../../tokens/icons/glyphs.json").readText()) as Map<*, *>
        val glyphs = source["glyphs"] as Map<*, *>
        // The shared set covers every semantic icon; the chat keys are the ones this kit draws from it so far.
        assertTrue(glyphs.keys.containsAll(names), (names - glyphs.keys).toString())
        for (name in names) {
            val paths = (glyphs[name] as Map<*, *>)["paths"] as List<*>
            val expected = paths.flatMap { PathParser().parsePathString(it as String).toNodes() }
            val vector = flareIconVector(name)
            assertEquals(expected, vector.root.flatMap { (it as VectorPath).pathData }, name)
            assertEquals(name == "back" || name == "send", vector.autoMirror, name)
        }
    }
}
