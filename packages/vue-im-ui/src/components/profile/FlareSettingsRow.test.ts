// @vitest-environment happy-dom
import { describe, expect, it } from 'vitest';
import { mount } from '@vue/test-utils';
import Row from './FlareSettingsRow.vue';

describe('shared settings row', () => {
  it('marks the stored choice and prevents selection while disabled', async () => {
    const item = { key: 'all', label: 'Everyone', kind: 'select' as const, value: true };
    const row = mount(Row, { props: { item } });
    expect(row.attributes('aria-pressed')).toBe('true');
    await row.trigger('click');
    expect(row.emitted('select')).toEqual([[item]]);
    await row.setProps({ item: { ...item, disabled: true, value: false } });
    expect(row.attributes('aria-pressed')).toBe('false');
    await row.trigger('click');
    expect(row.emitted('select')).toHaveLength(1);
  });

  it('associates toggle help with one named switch and keeps whole-row activation', async () => {
    const item = { key: 'stranger', label: 'Messages', kind: 'toggle' as const, value: false, detail: 'People outside your contacts.' };
    const row = mount(Row, { props: { item } });
    const label = row.get('.flare-settings__label');
    const description = row.get('.flare-settings__toggle-description');
    expect(row.attributes('aria-labelledby')).toBe(label.attributes('id'));
    expect(row.attributes('aria-describedby')).toBe(description.attributes('id'));
    expect(row.attributes('role')).toBe('switch');
    expect(row.element.querySelector('[role="switch"]')).toBeNull();
    await description.trigger('click');
    expect(row.emitted('toggle')).toEqual([[item, true]]);
    row.unmount();
  });
  it('reports one toggle from the entire row and respects disabled state', async () => {
    const item = { key: 'mute', label: '消息免打扰', kind: 'toggle' as const, value: false };
    const row = mount(Row, { props: { item } });
    expect(row.attributes('role')).toBe('switch');
    expect(row.attributes('aria-checked')).toBe('false');
    const track = row.get('.flare-switch--sm');
    expect(track.element.tagName).toBe('SPAN');
    expect(track.attributes('aria-hidden')).toBe('true');
    expect(row.element.querySelector('[role="switch"]')).toBeNull();
    await track.trigger('click');
    expect(row.emitted('toggle')).toEqual([[item, true]]);
    await row.setProps({ item: { ...item, disabled: true } });
    await row.trigger('click');
    expect(row.emitted('toggle')).toHaveLength(1);
    row.unmount();
  });
  it('marks the row the other pane is showing, separately from disabled and read-only', () => {
    // 设置列表被当成导航列用时（左边四个入口、右边加载对应名单）必须标出当前那条，
    // 否则读的人看不出左右的对应关系。
    const plain = mount(Row, { props: { item: { key: 'friends', label: '好友', kind: 'navigation' as const } } });
    expect(plain.classes()).not.toContain('is-current');
    expect(plain.attributes('aria-current')).toBeUndefined();
    const current = mount(Row, { props: { item: { key: 'friends', label: '好友', kind: 'navigation' as const, current: true } } });
    expect(current.classes()).toContain('is-current');
    expect(current.attributes('aria-current')).toBe('true');
    plain.unmount();
    current.unmount();
  });
  it('renders an in-place action as a button without a chevron, keeping detail, danger and icon composition', async () => {
    const row = mount(Row, { props: { item: { key: 'clear', label: '清空记录', kind: 'action', danger: true, detail: '不可撤销' } }, slots: { icon: '<svg aria-hidden="true"></svg>' } });
    expect(row.element.tagName).toBe('BUTTON');
    expect(row.text()).toContain('不可撤销');
    expect(row.classes()).toContain('is-danger');
    expect(row.find('.flare-settings__chev').exists()).toBe(false);
    await row.trigger('click'); expect(row.emitted('select')).toHaveLength(1);
    row.unmount();
  });
  it('renders a value as read-only information, not a control', async () => {
    const row = mount(Row, { props: { item: { key: 'version', label: '版本', kind: 'value', detail: '2.0.0' } } });
    expect(row.element.tagName).toBe('DIV');
    expect(row.attributes('role')).toBeUndefined();
    expect(row.attributes('tabindex')).toBeUndefined();
    expect(row.find('button').exists()).toBe(false);
    expect(row.find('.flare-settings__chev').exists()).toBe(false);
    expect(row.text()).toContain('版本');
    expect(row.text()).toContain('2.0.0');
    await row.trigger('click');
    expect(row.emitted('select')).toBeUndefined();
    row.unmount();
  });
  it('gives rows that open something a chevron, including rows without a kind', () => {
    const nav = mount(Row, { props: { item: { key: 'qr', label: '我的二维码', kind: 'navigation' } } });
    const bare = mount(Row, { props: { item: { key: 'storage', label: '存储空间' } } });
    expect(nav.find('.flare-settings__chev').exists()).toBe(true);
    expect(bare.find('.flare-settings__chev').exists()).toBe(true);
    nav.unmount(); bare.unmount();
  });
  it('puts a long value on its own lines under the label instead of squeezing the label', () => {
    const short = mount(Row, { props: { item: { key: 'name', label: '群名称', kind: 'value', detail: '2.0 发版协调' } } });
    expect(short.classes()).not.toContain('is-stacked');
    const long = mount(Row, { props: { item: { key: 'announcement', label: '群公告', kind: 'value', detail: '发版当天所有问题统一在本群同步，线上告警请直接 @徐知远。' } } });
    expect(long.classes()).toContain('is-stacked');
    expect(long.get('.flare-settings__label').text()).toBe('群公告');
    const toggle = mount(Row, { props: { item: { key: 'mute', label: '消息免打扰', kind: 'toggle', value: true, detail: '这是一段很长很长很长很长的说明文字' } } });
    expect(toggle.classes()).not.toContain('is-stacked');
    short.unmount(); long.unmount(); toggle.unmount();
  });
  it('draws the red dot between the value and the chevron, named for a screen reader', () => {
    const row = mount(Row, { props: { item: { key: 'about', label: '关于', kind: 'navigation' as const, detail: '2.3.2', badge: true } } });
    const dot = row.get('.flare-settings__dot');
    expect(dot.attributes('role')).toBe('img');
    expect(dot.attributes('aria-label')).toBeTruthy();
    expect(dot.element.previousElementSibling?.classList.contains('flare-settings__detail')).toBe(true);
    expect(dot.element.nextElementSibling?.classList.contains('flare-settings__chev')).toBe(true);
    expect(row.find('.flare-settings__badge').exists()).toBe(false);
    row.unmount();
  });
  it('draws a tinted tile, a second line and a centred danger key on request', () => {
    const tiled = mount(Row, { props: { item: { key: 'groups', label: '群聊', icon: 'people', tile: true, sub: '位置 · 使用时' } } });
    expect(tiled.get('.flare-icon-tile').attributes('data-tile-tone')).toBe('green');
    expect(tiled.find('.flare-settings__ico').exists()).toBe(false);
    expect(tiled.get('.flare-settings__sub').text()).toBe('位置 · 使用时');
    const centered = mount(Row, { props: { item: { key: 'logout', label: '退出登录', icon: 'logout', kind: 'action' as const, danger: true, centered: true, detail: 'x' } } });
    expect(centered.classes()).toContain('is-centered');
    expect(centered.find('.flare-settings__ico').exists()).toBe(false);
    expect(centered.find('.flare-settings__detail').exists()).toBe(false);
    tiled.unmount(); centered.unmount();
  });
  it('keeps a number the count badge, and draws no dot without a badge or on a toggle', () => {
    const counted = mount(Row, { props: { item: { key: 'requests', label: '新朋友', kind: 'navigation' as const, badge: 3 } } });
    expect(counted.get('.flare-settings__badge').text()).toBe('3');
    expect(counted.find('.flare-settings__dot').exists()).toBe(false);
    const plain = mount(Row, { props: { item: { key: 'about', label: '关于', kind: 'navigation' as const } } });
    expect(plain.find('.flare-settings__dot').exists()).toBe(false);
    const toggle = mount(Row, { props: { item: { key: 'mute', label: '消息免打扰', kind: 'toggle' as const, badge: true } } });
    expect(toggle.find('.flare-settings__dot').exists()).toBe(false);
    counted.unmount(); plain.unmount(); toggle.unmount();
  });
});
