import { createApp } from 'vue'
import { createPinia } from 'pinia'
import axios from 'axios'
import router from './router'
import App from './App.vue'
import { API_ORIGIN } from './services/api'
import './style.css'

// Configure global Axios baseURL so all direct axios.get('/api/v1/...') calls reach the Render backend
axios.defaults.baseURL = API_ORIGIN

// Attach auth token to all axios calls automatically
axios.interceptors.request.use((config) => {
  const token = localStorage.getItem('auth_token')
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

const app = createApp(App)
const pinia = createPinia()

app.use(pinia)
app.use(router)

app.mount('#app')
