import { createApp, h, ref } from 'vue';
import '@flareim/design-vue/style.css';
import Stage from './MessageSamples.vue';

createApp({
  setup() {
    const query = ref(location.search);
    window.addEventListener('popstate', () => { query.value = location.search; });
    return () => h(Stage, { key: query.value });
  },
}).mount('#app');
