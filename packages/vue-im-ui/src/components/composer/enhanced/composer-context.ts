import { computed, watch, type Ref } from "vue";
import { useFlareI18n } from "../../../shared/i18n/useFlareI18n";
import type { FlareComposerUploadPreview } from "../ComposerUploadStrip.vue";

/** The area above the editor and the availability of actions around it. */
export function useComposerContext(props: {
  disabled: boolean;
  readOnly: boolean;
  sendBlocked: boolean;
  sending: boolean;
  statusHint: string;
  editing: boolean;
  editId?: string;
  editPreview: string;
  replyId?: string;
  replySender: string;
  replyPreview: string;
  uploadItems: readonly FlareComposerUploadPreview[];
}, voicePanelOpen: Ref<boolean>, focusEditor: () => void) {
  const { t } = useFlareI18n();
  const editingBlocked = computed(() => props.disabled || props.readOnly || (props.editing && props.sending));
  const submissionBlocked = computed(() => editingBlocked.value || props.sendBlocked || props.sending);
  const disabledReason = computed(() => {
    if (editingBlocked.value && props.statusHint.trim()) return props.statusHint;
    return props.sendBlocked ? t("composer.offlineHint") : undefined;
  });
  // Voice has its own recording-specific explanation.
  const status = computed(() => voicePanelOpen.value ? "" : disabledReason.value || props.statusHint);
  const showReply = computed(() => Boolean(props.replySender.trim() || props.replyPreview.trim()));
  const showContext = computed(() => Boolean(status.value || props.editing || showReply.value || props.uploadItems.length));
  const hasUploading = computed(() => props.uploadItems.some((item) => (item.state ?? "uploading") === "uploading"));
  const replyPreviewWarn = computed(() => /fail|error|invalid|expired|warn/i.test(props.replyPreview));
  const replyTitle = computed(() => t("composer.replyTo", { name: props.replySender.trim() || t("composer.replyFallback") }));
  const sendTitle = computed(() => props.sending ? t("message.sending") : props.editing ? t("composer.saveEdit") : t("common.send"));

  // An updated summary of the same message must not pull focus from another control.
  const replyKey = computed(() => showReply.value ? props.replyId || `${props.replySender}\u0000${props.replyPreview}` : "");
  const editKey = computed(() => props.editing ? `edit\u0000${props.editId || props.editPreview}` : "");
  const stripKey = computed(() => editKey.value || replyKey.value);
  watch([replyKey, editKey], ([reply, edit], [oldReply, oldEdit]) => {
    if (editingBlocked.value || voicePanelOpen.value) return;
    if ((reply && reply !== oldReply) || (edit && edit !== oldEdit)) focusEditor();
  });
  return { editingBlocked, submissionBlocked, disabledReason, status, showReply, showContext, hasUploading,
    replyPreviewWarn, replyTitle, sendTitle, stripKey };
}
