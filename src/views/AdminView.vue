<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { useRoute } from 'vue-router';
import { LayoutDashboard, ClipboardList, CreditCard, CookingPot, PackageCheck, Truck, RefreshCw, LogOut, Search, Phone, Check, X, MessageCircle } from 'lucide-vue-next';
import { supabase, isSupabaseConfigured } from '../services/supabase';

type StaffRole = 'super_admin' | 'manager' | 'kitchen' | 'pickup' | 'delivery';
type Item = { id: string; sale_date: string; meat_cut: 'wings' | 'breast'; weight_grams: number; reception: 'pickup' | 'delivery'; address: string | null; landmark: string | null; production_status: string; delivery_status: string; total_ariary: number; deposit_ariary: number };
type Order = { id: string; order_number: string; customer_id: string; status: string; created_at: string; total_ariary: number; deposit_due_ariary: number; order_items: Item[]; customer?: { first_name: string; last_name: string; phone: string } };
type Payment = { id: string; order_id: string; operator: string; sender_phone: string; reference: string; amount_ariary: number; status: string; submitted_at: string };
const route = useRoute();
const email = ref(''), password = ref(''), busy = ref(false), message = ref(''), user = ref<any>(null), roles = ref<StaffRole[]>([]), orders = ref<Order[]>([]), payments = ref<Payment[]>([]), customers = ref<Record<string, Order['customer']>>({}), query = ref(''), updating = ref('');
const isManager = computed(() => roles.value.some(r => ['super_admin', 'manager'].includes(r)));
const activeSection = computed(() => route.path.replace('/admin', '').replace('/', '') || 'dashboard');
const sectionNames: Record<string, string> = { dashboard: 'Vue d’ensemble', commandes: 'Commandes', paiements: 'Paiements à vérifier', cuisine: 'Cuisine', recuperation: 'Récupération', livraison: 'Livraisons' };
const navItems = [{ key: 'dashboard', label: 'Vue d’ensemble', icon: LayoutDashboard, roles: ['super_admin', 'manager'] }, { key: 'commandes', label: 'Commandes', icon: ClipboardList, roles: ['super_admin', 'manager'] }, { key: 'paiements', label: 'Paiements', icon: CreditCard, roles: ['super_admin', 'manager'] }, { key: 'cuisine', label: 'Cuisine', icon: CookingPot, roles: ['super_admin', 'manager', 'kitchen'] }, { key: 'recuperation', label: 'Récupération', icon: PackageCheck, roles: ['super_admin', 'manager', 'pickup'] }, { key: 'livraison', label: 'Livraison', icon: Truck, roles: ['super_admin', 'manager', 'delivery'] }];
const visibleOrders = computed(() => orders.value.filter(o => { const c = customers.value[o.customer_id]; const text = [o.order_number, c?.first_name, c?.last_name, c?.phone, ...o.order_items.map(i => i.sale_date)].join(' ').toLowerCase(); return text.includes(query.value.toLowerCase()); }));
const pendingPayments = computed(() => payments.value.filter(p => p.status === 'pending'));
const allWeight = computed(() => orders.value.filter(o => o.status === 'confirmed').flatMap(o => o.order_items).reduce((n, i) => n + i.weight_grams, 0));
const totalRevenue = computed(() => orders.value.filter(o => o.status === 'confirmed').reduce((n, o) => n + o.total_ariary, 0));
function hasRole(list: string[]) { return roles.value.some(r => list.includes(r)); }
async function load() {
  if (!supabase) return;
  const { data: authData } = await supabase.auth.getUser(); user.value = authData.user;
  if (!user.value) return;
  const roleNames: StaffRole[] = ['super_admin', 'manager', 'kitchen', 'pickup', 'delivery'];
  const roleChecks = await Promise.all(roleNames.map(role => supabase!.rpc('has_staff_role', { allowed: [role] })));
  roles.value = roleNames.filter((_, i) => roleChecks[i].data === true);
  if (!roles.value.length) { message.value = 'Ce compte n’a pas de rôle autorisé pour le back-office.'; return; }
  const includeFinance = hasRole(['super_admin', 'manager', 'pickup', 'delivery']);
  const orderFields = includeFinance ? 'id,order_number,customer_id,status,created_at,total_ariary,deposit_due_ariary,order_items(id,sale_date,meat_cut,weight_grams,reception,address,landmark,production_status,delivery_status,total_ariary,deposit_ariary)' : 'id,order_number,customer_id,status,created_at,order_items(id,sale_date,meat_cut,weight_grams,reception,address,landmark,production_status,delivery_status)';
  const { data: rows, error } = await supabase.from('orders').select(orderFields).order('created_at', { ascending: false }).limit(300);
  if (error) { message.value = error.message; return; }
  orders.value = (rows ?? []) as unknown as Order[];
  if (hasRole(['super_admin', 'manager', 'pickup', 'delivery'])) {
    const ids = [...new Set(orders.value.map(o => o.customer_id))];
    if (ids.length) { const { data: people } = await supabase.from('customers').select('id,first_name,last_name,phone').in('id', ids); customers.value = Object.fromEntries((people ?? []).map(p => [p.id, { first_name: p.first_name, last_name: p.last_name, phone: p.phone }])); }
  }
  if (hasRole(['super_admin', 'manager', 'pickup', 'delivery'])) { const { data: paymentsRows } = await supabase.from('payments').select('id,order_id,operator,sender_phone,reference,amount_ariary,status,submitted_at').order('submitted_at', { ascending: false }).limit(300); payments.value = (paymentsRows ?? []) as Payment[]; }
}
async function login() { if (!supabase) return; busy.value = true; message.value = ''; const { error } = await supabase.auth.signInWithPassword({ email: email.value, password: password.value }); busy.value = false; if (error) message.value = error.message; else await load(); }
async function logout() { await supabase?.auth.signOut(); user.value = null; orders.value = []; payments.value = []; roles.value = []; }
async function refresh() { message.value = ''; await load(); }
async function updateItem(item: Item, field: 'production_status' | 'delivery_status', value: string) {
  if (!supabase) return; updating.value = item.id; message.value = '';
  const { error } = await supabase.rpc('update_item_status', { p_item_id: item.id, p_field: field, p_status: value });
  if (error) message.value = error.message; else await refresh(); updating.value = '';
}
async function reviewPayment(payment: Payment, decision: 'verified' | 'rejected') {
  if (!supabase) return; updating.value = payment.id; message.value = '';
  if (decision === 'verified' && payment.amount_ariary < (orders.value.find(o => o.id === payment.order_id)?.deposit_due_ariary ?? Number.MAX_SAFE_INTEGER)) { message.value = 'Le montant déclaré est inférieur à l’acompte demandé. Refusez cette déclaration et contactez le client pour régulariser.'; updating.value = ''; return; }
  const { error } = await supabase.rpc('review_payment', { p_payment_id: payment.id, p_decision: decision });
  if (error) { message.value = error.message; updating.value = ''; return; }
  await refresh(); updating.value = '';
}
function orderFor(itemId: string) { return orders.value.find(o => o.order_items.some(i => i.id === itemId)); }
function customerName(order: Order) { const c = customers.value[order.customer_id]; return c ? `${c.first_name} ${c.last_name}` : order.order_number; }
function ar(n: number) { return new Intl.NumberFormat('fr-FR').format(n) + ' Ar'; }
function dateLabel(date: string) { return new Date(`${date}T12:00:00+03:00`).toLocaleDateString('fr-FR', { day: 'numeric', month: 'short' }); }
function orderStatusLabel(order: Order) {
  if (order.status === 'confirmed') return 'Confirmée';

  if (payments.value.some(
    payment =>
      payment.order_id === order.id &&
      payment.status === 'rejected'
  )) {
    return 'Paiement refusé';
  }

  if (order.status === 'cancelled') return 'Annulée';

  return 'En attente de vérification';
}
function whatsappHref(order: Order) {
  const customer = customers.value[order.customer_id];

  if (!customer?.phone) return '';

  const paymentRejected = payments.value.some(
    payment => payment.order_id === order.id && payment.status === 'rejected'
  );

  // Le message est disponible pour une commande confirmée
  // ou dont le paiement a été refusé.
  if (order.status !== 'confirmed' && !paymentRejected) return '';

  let phone = customer.phone.replace(/\D/g, '');

  if (phone.startsWith('00')) {
    phone = phone.slice(2);
  }

  if (phone.startsWith('0')) {
    phone = `261${phone.slice(1)}`;
  } else if (phone.startsWith('3') && phone.length === 9) {
    phone = `261${phone}`;
  }

  const name = customer.first_name || 'mpanjifa hajaina';

  const text = order.status === 'confirmed'
    ? `Manao ahoana ${name}, voamarina ny kaomandinao Korea Hanina laharana ${order.order_number}.
${order.order_items.map(item =>
  `${dateLabel(item.sale_date)} : ${item.meat_cut === 'wings' ? 'elatry ny akoho' : 'tratra akoho tsy misy taolana'}, ${item.weight_grams} g`
).join('\n')}
Fitambarany : ${ar(order.total_ariary)}. Misaotra nisafidy anay!`
    : `Manao ahoana ${name}, nolavina ny fanamarinana ny fandoavanao ho an’ny kaomandy Korea Hanina laharana ${order.order_number}, ka tsy voamarina ny famindram-bola. Azafady jereo ny mombamomba ny famindrana na mifandraisa aminay mba handaminana izany.`;

  return `https://wa.me/${phone}?text=${encodeURIComponent(text)}`;
}
onMounted(load);
</script>

<template>
  <main class="admin-page">
    <header class="admin-top"><a class="brand-logo admin-logo" href="/" aria-label="Accueil"><img
          src="/brand/korea-hanina-logo.webp" alt="Korea Hanina"></a><span>ESPACE ÉQUIPE</span></header>
    <section v-if="!isSupabaseConfigured" class="admin-box">
      <p class="eyebrow red">CONFIGURATION REQUISE</p>
      <h1>CONNECTEZ<br><em>SUPABASE.</em></h1>
      <p>Renseignez l’URL et la clé publique du projet dans le fichier <code>.env</code> pour activer le back-office.
      </p>
      <RouterLink class="button primary" to="/">Retour au site</RouterLink>
    </section>
    <section v-else-if="!user" class="admin-box">
      <p class="eyebrow red">ESPACE PERSONNEL</p>
      <h1>CONNEXION<br><em>ÉQUIPE.</em></h1>
      <form @submit.prevent="login"><label class="field-label">E-mail<input v-model="email" class="text-input"
            type="email" required></label><label class="field-label">Mot de passe<input v-model="password"
            class="text-input" type="password" required></label>
        <p v-if="message" class="error-message">{{ message }}</p><button class="button primary full"
          :disabled="busy">{{ busy ? 'Connexion…' : 'Se connecter' }}</button>
      </form>
    </section>
    <section v-else-if="!roles.length && message" class="admin-box">
      <p class="eyebrow red">ACCÈS REFUSÉ</p>
      <h1>COMPTE<br><em>NON AUTORISÉ.</em></h1>
      <p>{{ message }}</p><button class="button outline" @click="logout">Déconnexion</button>
    </section>
    <div v-else class="admin-layout">
      <aside class="admin-sidebar">
        <div class="sidebar-caption">OPÉRATIONS</div>
        <RouterLink v-for="item in navItems.filter(n => hasRole(n.roles))" :key="item.key"
          :to="`/admin${item.key === 'dashboard' ? '' : '/' + item.key}`" class="admin-nav"
          :class="{ active: activeSection === item.key }">
          <component :is="item.icon" :size="17" />{{ item.label }}<span
            v-if="item.key === 'paiements' && pendingPayments.length" class="nav-count">{{ pendingPayments.length }}</span>
        </RouterLink>
        <div class="sidebar-bottom"><span>{{ user.email }}</span><button @click="logout">
            <LogOut :size="16" /> Déconnexion
          </button></div>
      </aside>
      <section class="admin-content">
        <div class="admin-page-heading">
          <div>
            <p class="eyebrow red">ESPACE ÉQUIPE · {{ sectionNames[activeSection] ?? 'OPÉRATIONS' }}</p>
            <h1>
              {{ activeSection === 'dashboard' ? 'VUE' : sectionNames[activeSection]?.toUpperCase() ?? 'ESPACE' }}<br><em>{{ activeSection === 'dashboard' ? 'D’ENSEMBLE.' : '' }}</em>
            </h1>
          </div><button class="button outline refresh-button" :disabled="busy" @click="refresh">
            <RefreshCw :size="16" /> Actualiser
          </button>
        </div>
        <p v-if="message" class="error-message admin-message">{{ message }}</p>
        <template v-if="activeSection === 'dashboard'">
          <div class="metric-grid">
            <article><span>COMMANDES</span><b>{{ orders.length }}</b><small>Toutes dates</small></article>
            <article><span>ACOMPTES À VÉRIFIER</span><b>{{ pendingPayments.length }}</b><small>Déclarations en
                attente</small></article>
            <article><span>POIDS CONFIRMÉ</span><b>{{ (allWeight / 1000).toLocaleString('fr-FR') }} kg</b><small>Production
                à prévoir</small></article>
            <article><span>VENTES CONFIRMÉES</span><b>{{ ar(totalRevenue) }}</b><small>Montant commercial</small>
            </article>
          </div>
          <div class="admin-block-title">
            <h2>COMMANDES RÉCENTES</h2>
            <RouterLink to="/admin/commandes">Voir toutes
              <ArrowRight :size="15" />
            </RouterLink>
          </div>
          <div class="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>COMMANDE</th>
                  <th>CLIENT</th>
                  <th>DATES</th>
                  <th>POIDS</th>
                  <th>STATUT</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="order in orders.slice(0, 8)" :key="order.id">
                  <td><b>{{ order.order_number }}</b><small>{{ new
                    Date(order.created_at).toLocaleDateString('fr-FR')}}</small></td>
                  <td>{{ customerName(order) }}<small>{{ customers[order.customer_id]?.phone }}</small></td>
                  <td>{{order.order_items.map(i => dateLabel(i.sale_date)).join(' · ')}}</td>
                  <td>{{order.order_items.reduce((sum, i) => sum + i.weight_grams, 0)}} g</td>
                  <td><span class="status">{{ orderStatusLabel(order) }}</span></td>
                </tr>
              </tbody>
            </table>
          </div>
        </template>
        <template v-else-if="activeSection === 'commandes'">
          <div class="admin-toolbar"><label class="admin-search">
              <Search :size="16" /><input v-model="query" placeholder="Nom, téléphone, numéro, date…">
            </label><span>{{ visibleOrders.length }} commande(s)</span></div>
          <div class="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>COMMANDE</th>
                  <th>CLIENT</th>
                  <th>DATES</th>
                  <th>POIDS</th>
                  <th>TOTAL</th>
                  <th>STATUT</th>
                  <th>WHATSAPP</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="order in visibleOrders" :key="order.id">
                  <td><b>{{ order.order_number }}</b><small>{{ new Date(order.created_at).toLocaleString('fr-FR') }}</small>
                  </td>
                  <td>{{ customerName(order) }}<small>{{ customers[order.customer_id]?.phone }}</small></td>
                  <td>{{order.order_items.map(i => dateLabel(i.sale_date)).join(' · ')}}</td>
                  <td>{{order.order_items.reduce((sum, i) => sum + i.weight_grams, 0)}} g</td>
                  <td>{{ ar(order.total_ariary) }}</td>
                  <td><span class="status">{{ orderStatusLabel(order) }}</span></td>
                  <td>
                    <a
                      v-if="whatsappHref(order)"
                      class="button outline whatsapp-button"
                      :href="whatsappHref(order)"
                      target="_blank"
                      rel="noopener noreferrer"
                    >
                      <MessageCircle :size="15" />
                      Hanokatra WhatsApp
                    </a>

                    <span v-else class="whatsapp-unavailable">
                      Rehefa voamarina
                    </span>
                  </td>
                </tr>
              </tbody>
            </table>
            <p v-if="!visibleOrders.length" class="empty-cart">Aucune commande trouvée.</p>
          </div>
        </template>
        <template v-else-if="activeSection === 'paiements'">
          <div class="payment-queue">
            <article v-for="payment in pendingPayments" :key="payment.id" class="payment-card">
              <div class="payment-card-head"><span class="status">À
                  vérifier</span><b>{{ orderFor(payment.order_id)?.order_number }}</b><small>{{ new
                    Date(payment.submitted_at).toLocaleString('fr-FR')}}</small></div>
              <div class="payment-data">
                <div>
                  <span>CLIENT</span><b>{{ orderFor(payment.order_id) ? customerName(orderFor(payment.order_id)!) : '—' }}</b>
                </div>
                <div><span>OPÉRATEUR</span><b>{{ payment.operator === 'mvola' ? 'MVola' : 'Orange Money' }}</b></div>
                <div><span>ÉMETTEUR</span><b>{{ payment.sender_phone }}</b></div>
                <div><span>RÉFÉRENCE</span><b>{{ payment.reference }}</b></div>
                <div><span>ACOMPTE ATTENDU</span><b>{{ ar(orderFor(payment.order_id)?.deposit_due_ariary ?? 0) }}</b></div>
                <div><span>DÉCLARÉ</span><b>{{ ar(payment.amount_ariary) }}</b></div>
              </div>
              <p class="payment-reminder">Vérifiez la réception réelle du transfert dans le compte Mobile Money avant de
                valider.</p>
              <div class="payment-actions"><button class="button outline" :disabled="updating === payment.id"
                  @click="reviewPayment(payment, 'rejected')">
                  <X :size="16" /> Refuser
                </button><button class="button primary" :disabled="updating === payment.id"
                  @click="reviewPayment(payment, 'verified')">
                  <Check :size="16" /> Paiement reçu
                </button></div>
            </article>
            <p v-if="!pendingPayments.length" class="empty-cart">Aucun paiement en attente de vérification.</p>
          </div>
        </template>
        <template v-else-if="activeSection === 'cuisine'">
          <div class="work-list"><template v-for="order in orders.filter(o => o.status === 'confirmed')" :key="order.id">
              <article v-for="item in order.order_items.filter(i => i.production_status !== 'ready')" :key="item.id"
                class="work-card">
                <div><span class="work-date">{{ dateLabel(item.sale_date) }}</span>
                  <h3>{{ order.order_number }}</h3>
                  <p>{{ item.meat_cut === 'wings' ? 'Ailes' : 'Blanc désossé' }} · {{ item.weight_grams }} g ·
                    {{ item.reception === 'pickup' ? 'Récupération' : 'Livraison' }}</p>
                  <small>{{ item.production_status === 'in_progress' ? 'En préparation' : 'À préparer' }}</small>
                </div>
                <div class="work-actions"><button v-if="item.production_status === 'to_prepare'" class="button outline"
                    :disabled="updating === item.id"
                    @click="updateItem(item, 'production_status', 'in_progress')">Commencer</button><button
                    class="button primary" :disabled="updating === item.id"
                    @click="updateItem(item, 'production_status', 'ready')">Prête</button></div>
              </article>
            </template>
            <p v-if="!orders.some(o => o.status === 'confirmed' && o.order_items.some(i => i.production_status !== 'ready'))"
              class="empty-cart">Aucune commande à préparer.</p>
          </div>
        </template>
        <template v-else-if="activeSection === 'recuperation'">
          <div class="work-list"><template v-for="order in orders.filter(o => o.status === 'confirmed')" :key="order.id">
              <article
                v-for="item in order.order_items.filter(i => i.reception === 'pickup' && i.production_status === 'ready' && i.delivery_status !== 'picked_up')"
                :key="item.id" class="work-card">
                <div><span class="work-date">{{ dateLabel(item.sale_date) }}</span>
                  <h3>{{ order.order_number }} · {{ customerName(order) }}</h3>
                  <p>{{ item.meat_cut === 'wings' ? 'Ailes' : 'Blanc désossé' }} · {{ item.weight_grams }} g ·
                    {{ customers[order.customer_id]?.phone }}</p><small>Montant total : {{ ar(item.total_ariary) }}</small>
                </div>
                <div class="work-actions"><a v-if="customers[order.customer_id]?.phone" class="button outline"
                    :href="`tel:${customers[order.customer_id]?.phone}`">
                    <Phone :size="15" /> Appeler
                  </a><button class="button primary" :disabled="updating === item.id"
                    @click="updateItem(item, 'delivery_status', 'picked_up')">Remise effectuée</button></div>
              </article>
            </template>
            <p v-if="!orders.some(o => o.status === 'confirmed' && o.order_items.some(i => i.reception === 'pickup' && i.production_status === 'ready' && i.delivery_status !== 'picked_up'))"
              class="empty-cart">Aucune commande prête à remettre.</p>
          </div>
        </template>
        <template v-else-if="activeSection === 'livraison'">
          <div class="work-list"><template v-for="order in orders.filter(o => o.status === 'confirmed')" :key="order.id">
              <article
                v-for="item in order.order_items.filter(i => i.reception === 'delivery' && i.delivery_status !== 'delivered')"
                :key="item.id" class="work-card">
                <div><span class="work-date">{{ dateLabel(item.sale_date) }}</span>
                  <h3>{{ order.order_number }} · {{ customerName(order) }}</h3>
                  <p>{{ item.meat_cut === 'wings' ? 'Ailes' : 'Blanc désossé' }} · {{ customers[order.customer_id]?.phone }} ·
                    {{ item.weight_grams }} g</p><small>{{ item.address }} · Repère : {{ item.landmark }} · Solde dû :
                    {{ ar(item.total_ariary - item.deposit_ariary) }}</small>
                </div>
                <div class="work-actions"><a v-if="customers[order.customer_id]?.phone" class="button outline"
                    :href="`tel:${customers[order.customer_id]?.phone}`">
                    <Phone :size="15" /> Appeler
                  </a><button v-if="item.delivery_status === 'waiting' || item.delivery_status === 'failed'"
                    class="button outline" :disabled="updating === item.id"
                    @click="updateItem(item, 'delivery_status', 'in_transit')">Départ en livraison</button><button
                    class="button primary" :disabled="updating === item.id"
                    @click="updateItem(item, 'delivery_status', 'delivered')">Livrée</button></div>
              </article>
            </template>
            <p v-if="!orders.some(o => o.status === 'confirmed' && o.order_items.some(i => i.reception === 'delivery' && i.delivery_status !== 'delivered'))"
              class="empty-cart">Aucune livraison à effectuer.</p>
          </div>
        </template>
      </section>
    </div>
  </main>
</template>
