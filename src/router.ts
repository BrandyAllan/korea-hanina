import { createRouter, createWebHistory } from 'vue-router';
const HomeView=()=>import('./views/HomeView.vue');
const CheckoutView=()=>import('./views/CheckoutView.vue');
const AdminView=()=>import('./views/AdminView.vue');
export default createRouter({history:createWebHistory(),routes:[{path:'/',component:HomeView},{path:'/commander',component:CheckoutView},{path:'/admin/login',component:AdminView},{path:'/admin',component:AdminView},{path:'/admin/:section',component:AdminView},{path:'/:pathMatch(.*)*',redirect:'/'}]});
