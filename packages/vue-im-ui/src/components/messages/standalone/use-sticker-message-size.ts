import { computed, shallowRef, watch } from "vue";
import { flareDesignTokens } from "@flareim/design-tokens";

const { messageStickerSize, messageStickerPixelScale, messageStickerPlaceholderSize } = flareDesignTokens.sizes.component;

export function useStickerMessageSize(props: {
  src?: string;
  loadSrc?: () => Promise<string | undefined>;
  width?: number;
  height?: number;
}) {
  const pixels = shallowRef<{ width: number; height: number }>();
  watch([() => props.src, () => props.loadSrc], () => { pixels.value = undefined; });

  function measure(event: Event) {
    const image = event.target as HTMLImageElement;
    if (image.naturalWidth && image.naturalHeight) {
      pixels.value = { width: image.naturalWidth, height: image.naturalHeight };
    }
  }

  const sizeStyle = computed(() => {
    const { width = 0, height = 0 } = pixels.value ?? props;
    if (!(width > 0 && height > 0 && Number.isFinite(width) && Number.isFinite(height))) {
      return { width: messageStickerPlaceholderSize, height: messageStickerPlaceholderSize };
    }
    const scale = Math.min(Number(messageStickerPixelScale), parseFloat(messageStickerSize) / Math.max(width, height));
    return { width: `${width * scale}px`, height: `${height * scale}px` };
  });
  return { sizeStyle, measure };
}
