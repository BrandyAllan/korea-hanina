<script setup lang="ts">
import { onMounted, ref } from 'vue'; import { ArrowRight, MapPin, Phone } from 'lucide-vue-next'; import SiteHeader from '../components/SiteHeader.vue'; import { saleDates } from '../domain/orders'; import { supabase } from '../services/supabase';
const dates = ref(saleDates.map(d => ({ ...d })));
onMounted(async () => { if (!supabase) return; const { data } = await supabase.from('sale_sessions').select('id,is_open,deadline,delivery_open,pickup_open'); if (data) dates.value = dates.value.map(d => { const live = data.find(s => s.id === d.id); return live ? { ...d, open: live.is_open && Date.parse(live.deadline) > Date.now(), delivery: live.delivery_open && d.id !== '2026-12-25' } : { ...d, open: false }; }); });
const facebook = import.meta.env.VITE_FACEBOOK_URL as string | undefined;
</script>
<template>
    <div class="site-shell">
        <SiteHeader />
        <main>
            <section class="hero wrap">
                <div class="hero-copy">
                    <p class="eyebrow"><span class="dot"></span> ÉDITION SPÉCIALE · FÊTES 2026</p>
                    <h1>DU CROUSTILLANT.<br>DU GOÛT.<br><em>DU CORÉEN.</em></h1>
                    <p class="hero-lede">Le poulet frit coréen à partager pour les fêtes. Choisissez entre ailes et
                        blanc de poulet désossé.</p>
                    <div class="hero-price"><strong>42 000 <small>Ar / kg</small></strong><span>À partir de 250 g · 10
                            500 Ar</span></div>
                    <RouterLink to="/commander" class="button primary">Je précommande
                        <ArrowRight :size="18" />
                    </RouterLink>
                    <p class="hero-note"><span>25 DÉC.</span><b>—</b><span>31 DÉC.</span><b>—</b><span>1<sup>ER</sup>
                            JANV.</span></p>
                </div>
                <div class="hero-art" aria-label="Illustration stylisée temporaire du produit">
                    <div class="art-stamp">치킨<br><small>THE ORIGINAL</small></div>
                    <img
                        class="hero-product-photo"
                        src="/images/chicken.png"
                        alt="Poulet frit coréen Korea Hanina"
                    >
                    <div class="art-caption">FRIT · TENDRE · À PARTAGER</div>
                </div>
            </section>
            <div class="ticker">
                <div>KOREAN FRIED CHICKEN <b>✳</b> ORIGINAL <b>✳</b> SPÉCIAL FÊTES <b>✳</b> KOREAN FRIED CHICKEN
                    <b>✳</b> ORIGINAL <b>✳</b></div>
            </div>
            <section id="produit" class="product-section wrap">
                <div class="section-label">01 / LE PRODUIT</div>
                <div class="product-grid">
                    <div>
                        <p class="eyebrow red">LA RECETTE SIGNATURE</p>
                        <h2>THE<br><em>ORIGINAL</em></h2>
                    </div>
                    <div class="product-copy">
                        <h3>Notre poulet frit coréen</h3>
                        <p>Une même recette, au choix avec des ailes ou du blanc de poulet désossé. Le poids indiqué
                            correspond au poids final préparé.</p>
                        <ul>
                            <li>Ailes ou blanc désossé</li>
                            <li>42 000 Ar / kg pour les deux choix</li>
                            <li>Quantité personnalisable dès 250 g</li>
                        </ul>
                        <RouterLink to="/commander" class="text-link">Choisir ma date et mon morceau
                            <ArrowRight :size="17" />
                        </RouterLink>
                    </div>
                    <div class="product-number">42<small>AR / G</small></div>
                </div>
            </section>
            <section id="dates" class="dates-section">
                <div class="wrap">
                    <div class="dates-heading">
                        <div>
                            <p class="eyebrow">02 / À VOS AGENDAS</p>
                            <h2>LES DATES<br><em>À PARTAGER.</em></h2>
                        </div>
                        <p>Choisissez une ou plusieurs dates.<br>Les précommandes ferment à midi la veille.</p>
                    </div>
                    <div class="date-grid">
                        <article v-for="(date, index) in dates" :key="date.id" class="date-card"
                            :class="{ dark: index === 1, closed: !date.open }">
                            <div class="date-number">{{ date.short }}</div>
                            <p class="date-name">{{ date.label }}</p>
                            <div class="date-detail"><span>DATE LIMITE</span><b>{{ date.deadline }}</b></div>
                            <div class="date-detail"><span>RÉCEPTION</span><b>{{ date.details }}</b></div>
                            <RouterLink v-if="date.open" class="date-add"
                                :to="{ path: '/commander', query: { date: date.id } }">Choisir date et quantité
                                <ArrowRight :size="17" />
                            </RouterLink><button v-else class="date-add" disabled>Précommandes clôturées</button>
                        </article>
                    </div>
                    <p class="date-footnote">Le 25 décembre, la livraison n'est pas disponible. Le circuit des
                        livraisons sera organisé par notre équipe selon les adresses reçues.</p>
                </div>
            </section>
            <section id="commander" class="steps-section wrap">
                <div class="section-label">03 / SIMPLE COMME BONJOUR</div>
                <h2>COMMENT<br><em>COMMANDER ?</em></h2>
                <div class="steps">
                    <article><span>01</span>
                        <h3>Choisissez</h3>
                        <p>Sélectionnez votre quantité et une ou plusieurs dates de fête.</p>
                    </article>
                    <article><span>02</span>
                        <h3>Confirmez</h3>
                        <p>Versez un acompte de 50 % du prix du poulet par MVola ou Orange Money.</p>
                    </article>
                    <article><span>03</span>
                        <h3>Savourez</h3>
                        <p>Récupérez votre commande ou recevez-la en livraison selon la date.</p>
                    </article>
                </div>
                <RouterLink to="/commander" class="button primary">Commencer ma commande
                    <ArrowRight :size="18" />
                </RouterLink>
            </section>
            <section class="delivery-section">
                <div class="wrap delivery-inner">
                    <div>
                        <p class="eyebrow">RÉCUPÉRATION & LIVRAISON</p>
                        <h2>ON SE<br><em>RETROUVE ?</em></h2>
                    </div>
                    <div class="delivery-info">
                        <p>
                            <MapPin :size="19" /> <span><b>Récupération gratuite</b><br>Dépôt de médicaments en face de
                                Jovena, arrêt Lasantsy.</span>
                        </p>
                        <p>
                            <ArrowRight :size="19" /> <span><b>Livraison · 4 000 Ar / journée</b><br>Alentours
                                d'Ambohimangakely. Le circuit est organisé par notre équipe.</span>
                        </p><a class="button light" href="https://wa.me/261343763743" target="_blank" rel="noreferrer">
                            <Phone :size="17" /> Nous écrire sur WhatsApp
                        </a>
                    </div>
                </div>
            </section>
        </main>
        <footer class="footer">
            <div class="wrap footer-inner"><a class="brand-logo footer-logo" href="/" aria-label="Accueil"><img
                        src="/brand/korea-hanina-logo-footer.png" alt="Korea Hanina"></a>
                <p>DU CROUSTILLANT. DU GOÛT. DU CORÉEN.</p>
                <div class="footer-links"><a href="mailto:brandyratsimbaharison46@gmail.com">E-mail</a><a
                        v-if="facebook" :href="facebook" target="_blank" rel="noreferrer">Facebook</a>
                    <RouterLink to="/commander">Suivre ma commande</RouterLink>
                </div><small>© 2026 · 치킨</small>
            </div>
        </footer>
    </div>
</template>
