export default defineNuxtConfig({
  compatibilityDate: '2026-12-01',
  devtools: { enabled: true },
  modules: ['@nuxtjs/supabase'],
  css: ['~/assets/css/main.css'],
  app: { head: { title: 'BuhosPro Concreting Services', meta: [{ name: 'viewport', content: 'width=device-width, initial-scale=1' }, { name: 'description', content: 'Instant concreting estimates, quotations and job tracking' }] } },
  supabase: { types: false, redirectOptions: { login: '/login', callback: '/confirm', include: ['/jobs(/*)?','/profile','/crew(/*)?','/calendar','/admin(/*)?'], exclude: [], saveRedirectToCookie: true } }
})
