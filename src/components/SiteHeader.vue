<script setup
    lang="ts">    import { ShoppingBag } from 'lucide-vue-next'; import { useCart } from '../stores/cart'; const cart = useCart();</script>
<template>
    <header class="site-header">
        <a class="brand-logo" href="/" aria-label="Accueil">
            <img src="/brand/korea-hanina-logo.webp" alt="Korea Hanina">
        </a>
        <nav>
            <a href="/#produit">Notre poulet</a>
            <a href="/#dates">Les dates</a>
            <a href="/#commander">Comment commander</a>
        </nav>
        <RouterLink class="header-cta" to="/commander">Précommander <span>↗</span></RouterLink>
        <RouterLink class="mobile-cart" to="/commander" aria-label="Voir le panier">
            <ShoppingBag :size="21" /><i v-if="cart.count">{{ cart.count }}</i>
        </RouterLink>
    </header>
</template>
