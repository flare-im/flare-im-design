// @vitest-environment happy-dom
import { describe, expect, it } from 'vitest';
import { mount } from '@vue/test-utils';
import { defineComponent, h } from 'vue';
import { useFlareI18nProvider } from '../../shared/i18n/useFlareI18n';
import { resolveFlareMessage } from '../../shared/i18n/messages';
import Input from './FlareInput.vue';

describe('shared input interactions', () => {
  it('keeps a private entry out of its model events and markup', async () => {
    const wrapper = mount(Input, { props: { secure: true, privateEntry: true } });
    const input = wrapper.get('input');
    await input.setValue('sensitive sample');
    expect(input.element.value).toBe('sensitive sample');
    expect(input.attributes('value')).toBeUndefined();
    expect(wrapper.emitted('update:modelValue')).toBeUndefined();
    wrapper.unmount();
  });
  it('retains email semantics and a length limit without displaying an auth-field counter', async () => {
    const wrapper = mount(Input, { props: { type: 'email', maxLength: 254, showCount: false } });
    expect(wrapper.get('input').attributes('type')).toBe('email');
    expect(wrapper.get('input').attributes('maxlength')).toBe('254');
    expect(wrapper.find('.flare-input__count').exists()).toBe(false);
    await wrapper.setProps({ secure: true, revealable: true });
    expect(wrapper.get('input').attributes('type')).toBe('password');
    await wrapper.get('button.flare-input__reveal').trigger('click');
    expect(wrapper.get('input').attributes('type')).toBe('text');
    wrapper.unmount();
  });
  it('does not submit while confirming an IME composition', async () => {
    const wrapper = mount(Input, { props: { modelValue: '你好' } });
    await wrapper.get('input').trigger('keydown', { key: 'Enter', isComposing: true });
    expect(wrapper.emitted('submit')).toBeUndefined();
    await wrapper.get('input').trigger('keydown', { key: 'Enter', isComposing: false });
    expect(wrapper.emitted('submit')).toHaveLength(1);
    await wrapper.setProps({ disabled: true });
    await wrapper.get('input').trigger('keydown', { key: 'Enter' });
    expect(wrapper.emitted('submit')).toHaveLength(1);
    wrapper.unmount();
  });
  it('focuses the actual field and exposes clearing as a keyboard button', async () => {
    const wrapper = mount(Input, { attachTo: document.body, props: { modelValue: 'draft', autofocus: true, clearable: true, maxLength: 8 } });
    expect(document.activeElement).toBe(wrapper.get('input').element);
    expect(wrapper.get('input').attributes('maxlength')).toBe('8');
    const clear = wrapper.get('button');
    expect(clear.attributes('aria-label')).toBeTruthy();
    await clear.trigger('click');
    expect(wrapper.emitted('update:modelValue')).toEqual([['']]);
    wrapper.unmount();
  });
  it('names its keys in the i18n provider\'s language when no FlareUiProvider is mounted (a plugin page)', () => {
    const wrapper = mount(defineComponent({
      setup() {
        useFlareI18nProvider('en-US', { persist: false });
        return () => h(Input, { modelValue: 'draft', clearable: true });
      },
    }));
    expect(wrapper.get('button.flare-input__clear').attributes('aria-label')).toBe(resolveFlareMessage('en-US', 'input.clear'));
    expect(resolveFlareMessage('en-US', 'input.clear')).not.toBe(resolveFlareMessage('zh-CN', 'input.clear'));
    wrapper.unmount();
  });
});
