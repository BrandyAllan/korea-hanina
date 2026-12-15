<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { useRoute } from 'vue-router';
import { ArrowLeft, ArrowRight, Check, Copy, Trash2 } from 'lucide-vue-next';
import SiteHeader from '../components/SiteHeader.vue';
import { useCart, type CartLine } from '../stores/cart';
import { saleDates, calculate, formatAr, type ChickenCut, type Reception, type SaleDate } from '../domain/orders';
import { isSupabaseConfigured, supabase } from '../services/supabase';

const route = useRoute();
const cart = useCart();
const step = ref(1);
const error = ref('');
const sent = ref(false);
const orderNumber = ref('');
const availableDates = ref<SaleDate[]>(saleDates.map(d => ({ ...d })));
const selectedDate = ref<string | null>(saleDates.some(d => d.id === route.query.date) ? String(route.query.date) : null);
const draftCut = ref<ChickenCut | null>(null);
const draftWeight = ref<number | null>(null);
const draftReception = ref<Reception | null>(null);
const draftAddress = ref('');
const draftLandmark = ref('');
const form = ref({ firstName: '', lastName: '', phone: '', channel: 'whatsapp', operator: 'mvola', sender: '', reference: '', declared: 0, accepted: false });

const selectedSession = computed(() => availableDates.value.find(d => d.id === selectedDate.value) ?? null);
const draftPrice = computed(() => draftWeight.value && draftReception.value && draftCut.value ? calculate(draftWeight.value, draftReception.value, draftCut.value) : null);
const draftTotalLabel = computed(() => draftPrice.value ? formatAr(draftPrice.value.total) : '');
const draftDepositLabel = computed(() => draftPrice.value ? formatAr(draftPrice.value.deposit) : '');
const total = computed(() => cart.lines.reduce((sum, line) => sum + calculate(line.weight, line.reception, line.cut).total, 0));
const deposit = computed(() => cart.lines.reduce((sum, line) => sum + calculate(line.weight, line.reception, line.cut).deposit, 0));

onMounted(async () => {
  if (!supabase) return;
  const { data } = await supabase.from('sale_sessions').select('id,is_open,deadline,delivery_open,pickup_open');
  if (!data) return;
  availableDates.value = availableDates.value.map(date => {
    const live = data.find(session => session.id === date.id);
    return live ? { ...date, open: live.is_open && Date.parse(live.deadline) > Date.now(), delivery: live.delivery_open && date.id !== '2026-12-25' } : { ...date, open: false };
  });
  if (selectedDate.value && !availableDates.value.find(d => d.id === selectedDate.value)?.open) selectedDate.value = null;
});

function chooseDate(date: SaleDate) {
  if (!date.open) return;
  selectedDate.value = date.id;
  draftCut.value = null;
  draftWeight.value = null;
  draftReception.value = null;
  draftAddress.value = '';
  draftLandmark.value = '';
  error.value = '';
}
function quickWeight(value: number) { draftWeight.value = value; }
function adjustWeight(delta: number) { draftWeight.value = Math.max(250, (draftWeight.value ?? 0) + delta); }
function addLine() {
  error.value = '';
  if (!selectedSession.value) return error.value = 'Choisissez une date encore ouverte.';
  if (!draftCut.value) return error.value = 'Choisissez ailes ou blanc de poulet.';
  if (!draftWeight.value || draftWeight.value < 250) return error.value = 'La quantité minimale est de 250 g.';
  if (!draftReception.value) return error.value = 'Choisissez un mode de réception.';
  if (draftReception.value === 'delivery' && (!draftAddress.value.trim() || !draftLandmark.value.trim())) return error.value = 'Renseignez l’adresse et le repère de livraison.';
  cart.add({ date: selectedSession.value.id, cut: draftCut.value, weight: Math.floor(draftWeight.value), reception: draftReception.value, address: draftAddress.value.trim(), landmark: draftLandmark.value.trim() });
  selectedDate.value = null;
  draftCut.value = null;
  draftWeight.value = null;
  draftReception.value = null;
  draftAddress.value = '';
  draftLandmark.value = '';
}
function editLine(line: CartLine) {
  cart.remove(line.date, line.cut);
  const date = availableDates.value.find(d => d.id === line.date);
  if (date) chooseDate(date);
  draftCut.value = line.cut;
  draftWeight.value = line.weight;
  draftReception.value = line.reception;
  draftAddress.value = line.address;
  draftLandmark.value = line.landmark;
  window.scrollTo({ top: 0, behavior: 'smooth' });
}
async function copy(text: string) { await navigator.clipboard?.writeText(text); }
async function submit() {
  error.value = '';
  if (!form.value.accepted) return error.value = 'Veuillez accepter les conditions de commande.';
  if (!/^((\+?261|0)\s?3\d\s?\d{2}\s?\d{3}\s?\d{2})$/.test(form.value.phone.replace(/[.\-]/g, ''))) return error.value = 'Vérifiez le numéro de téléphone malgache.';
  if (!form.value.sender || !form.value.reference || form.value.declared <= 0) return error.value = 'Complétez les informations du transfert.';
  if (isSupabaseConfigured && supabase) {
    const payload = {
      customer: { first_name: form.value.firstName, last_name: form.value.lastName, phone: form.value.phone, notification_channel: form.value.channel },
      lines: cart.lines.map(line => ({ sale_date: line.date, meat_cut: line.cut, weight_grams: line.weight, reception: line.reception, address: line.address, landmark: line.landmark })),
      payment: { operator: form.value.operator, sender_phone: form.value.sender, reference: form.value.reference, amount_ariary: Number(form.value.declared) }
    };
    const { data, error: rpcError } = await supabase.rpc('create_public_order', { payload });
    if (rpcError) return error.value = rpcError.message;
    orderNumber.value = String(data?.order_number ?? 'KH');
  } else {
    error.value = 'Le service de commande n’est pas encore configuré. Réessayez plus tard ou contactez-nous sur WhatsApp.';
    return;
  }
  sent.value = true;
  cart.lines = [];
  cart.persist();
}
</script>

<template>
  <div class="site-shell">
    <SiteHeader />
    <main class="checkout-page wrap">
      <RouterLink to="/" class="back-link">
        <ArrowLeft :size="16" /> Retour au site
      </RouterLink>
      <div v-if="sent" class="success-panel">
        <span class="success-icon">
          <Check :size="28" />
        </span>
        <p class="eyebrow red">DEMANDE ENREGISTRÉE</p>
        <h1>MERCI,<br><em>{{ form.firstName }}.</em></h1>
        <p>Commande <b>{{ orderNumber }}</b> transmise. Votre acompte est <b>en attente de vérification</b> par notre
          équipe. La référence seule ne confirme pas le paiement.</p>
        <a class="button primary" href="https://wa.me/261343763743" target="_blank" rel="noreferrer">Contacter notre
          équipe
          <ArrowRight :size="18" />
        </a>
      </div>
      <template v-else>
        <p class="eyebrow red">PRÉCOMMANDE · FÊTES 2026</p>
        <h1>VOTRE COMMANDE<br><em>À LA CARTE.</em></h1>
        <div class="progress"><span v-for="n in 3" :key="n" :class="{ active: step >= n }">{{ n }}</span><b>{{ ['', 'Dates &
            quantités','Vos coordonnées','Votre acompte'][step]}}</b></div>

        <section v-if="step === 1" class="order-builder">
          <div class="builder-main">
            <div class="builder-heading">
              <div>
                <p class="eyebrow red">ÉTAPE 1</p>
                <h2>CHOISISSEZ VOTRE DATE</h2>
              </div>
              <p>Ajoutez une ou plusieurs dates à votre précommande.</p>
            </div>
            <div class="date-picker-grid">
              <button v-for="date in availableDates" :key="date.id" class="date-picker"
                :class="{ active: selectedDate === date.id, closed: !date.open }" :disabled="!date.open"
                @click="chooseDate(date)">
                <strong>{{ date.short }}</strong><span>{{ date.label }}</span><small>{{ date.open ? date.deadline :
                  'Précommandes clôturées'}}</small><i>{{ date.open ? date.details : 'Date indisponible' }}</i>
              </button>
            </div>

            <div v-if="selectedSession" class="quantity-entry">
              <p class="eyebrow red">ÉTAPE 2 · {{ selectedSession.label.toUpperCase() }}</p>
              <h2>QUEL MORCEAU ?</h2>
              <div class="cut-choice-grid"><button class="cut-choice" :class="{ active: draftCut === 'wings' }"
                  @click="draftCut = 'wings'"><b>Ailes de poulet</b><small>42 000 Ar / kg</small></button><button
                  class="cut-choice" :class="{ active: draftCut === 'breast' }" @click="draftCut = 'breast'"><b>Blanc
                    désossé</b><small>42 000 Ar / kg</small></button></div>
              <h2>QUELLE QUANTITÉ ?</h2>
              <p class="helper-text">42 Ar / g · minimum 250 g</p>
              <div class="weight-control large"><button aria-label="Retirer 50 grammes"
                  @click="adjustWeight(-50)">−</button><input v-model.number="draftWeight" type="number" min="250"
                  step="1" placeholder="250" aria-label="Quantité en grammes"><span>g</span><button
                  aria-label="Ajouter 50 grammes" @click="adjustWeight(50)">+</button></div>
              <div class="quick-weights"><button v-for="weight in [250, 350, 500, 750, 1000, 2000]" :key="weight"
                  :class="{ selected: draftWeight === weight }" @click="quickWeight(weight)">{{ weight >= 1000 ? weight / 1000 + '
                  kg':weight+' g'}}</button></div>
              <fieldset class="receive-choice">
                <legend>Comment souhaitez-vous recevoir votre commande ?</legend>
                <label class="receive-option"><input v-model="draftReception" type="radio"
                    value="pickup"><span><b>Récupération gratuite</b><small>Dépôt en face de Jovena, arrêt
                      Lasantsy</small></span></label>
                <label v-if="selectedSession.delivery" class="receive-option"><input v-model="draftReception"
                    type="radio" value="delivery"><span><b>Livraison · 4 000 Ar</b><small>Alentours
                      d’Ambohimangakely</small></span></label>
              </fieldset>
              <div v-if="draftReception === 'delivery'" class="delivery-fields"><label class="field-label">Adresse de
                  livraison<input v-model="draftAddress" class="text-input"
                    placeholder="Quartier, rue, lot…"></label><label class="field-label">Repère<input
                    v-model="draftLandmark" class="text-input" placeholder="Un lieu facile à reconnaître"></label></div>
              <div v-if="draftPrice" class="draft-price"><span>{{ draftWeight }} g de
                  poulet</span><b>{{ draftTotalLabel }}</b><small>Acompte estimé : {{ draftDepositLabel }}</small></div>
              <p v-if="error" class="error-message">{{ error }}</p>
              <button class="button primary" :disabled="!draftCut || !draftWeight || draftWeight < 250 || !draftReception"
                @click="addLine">Ajouter cette date au panier
                <ArrowRight :size="18" />
              </button>
            </div>
            <div v-else class="choose-prompt">Choisissez une date ci-dessus pour préciser la quantité et la réception.
            </div>

            <div v-if="cart.lines.length" class="selected-orders">
              <h2>DATES DÉJÀ AJOUTÉES <span>{{ cart.count }}</span></h2>
              <article v-for="line in cart.lines" :key="line.date" class="selected-order-row">
                <div><b>{{ cart.dateLabel(line.date) }} · {{ line.cut === 'wings' ? 'Ailes' : 'Blanc
                    désossé'}}</b><small>{{ line.weight }} g ·
                    {{ line.reception === 'delivery' ? 'Livraison' : 'Récupération' }}</small></div>
                <strong>{{ formatAr(calculate(line.weight, line.reception, line.cut).total) }}</strong>
                <button class="text-link" @click="editLine(line)">Modifier</button>
                <button class="icon-button" aria-label="Supprimer cette date" @click="cart.remove(line.date)">
                  <Trash2 :size="17" />
                </button>
              </article>
            </div>
          </div>
          <aside class="summary">
            <p class="eyebrow">MON PANIER</p>
            <div><span>{{ cart.count }} date(s)</span><b>{{ formatAr(total) }}</b></div>
            <div><span>Acompte estimé</span><b>{{ formatAr(deposit) }}</b></div><small>L’acompte est de 50 % du prix du
              poulet. Les frais de livraison sont réglés dans le solde.</small><button class="button primary full"
              :disabled="!cart.lines.length" @click="step = 2">Continuer
              <ArrowRight :size="18" />
            </button>
            <p v-if="!cart.lines.length" class="summary-hint">Votre panier se remplit après avoir choisi la date, la
              quantité et le mode de réception.</p>
          </aside>
        </section>

        <section v-else-if="step === 2" class="form-panel">
          <p class="eyebrow red">ÉTAPE 2</p>
          <h2>MES COORDONNÉES</h2>
          <div class="form-grid"><label class="field-label">Prénom<input class="text-input" v-model="form.firstName"
                required></label><label class="field-label">Nom<input class="text-input" v-model="form.lastName"
                required></label><label class="field-label span-two">Téléphone<input class="text-input"
                v-model="form.phone" placeholder="034 00 000 00" required></label>
          </div>
          <div class="form-actions"><button class="button outline" @click="step = 1">
              <ArrowLeft :size="17" /> Modifier mon panier
            </button><button class="button primary" :disabled="!form.firstName || !form.lastName || !form.phone"
              @click="step = 3">Continuer
              <ArrowRight :size="18" />
            </button></div>
        </section>

        <section v-else class="form-panel">
          <p class="eyebrow red">ÉTAPE 3</p>
          <h2>MON ACOMPTE</h2>
          <p class="payment-intro">Transférez <b>{{ formatAr(deposit) }}</b> (hors frais éventuels de retrait), puis
            renseignez la référence reçue.</p>
          <div class="money-options"><button :class="{ chosen: form.operator === 'mvola' }"
              @click="form.operator = 'mvola'"><b>MVola</b><span>Alain Désiré</span><strong>+261 34 37 637
                43</strong><small @click.stop="copy('0343763743')">
                <Copy :size="14" /> Copier
              </small></button><button :class="{ chosen: form.operator === 'orange_money' }"
              @click="form.operator = 'orange_money'"><b>Orange Money</b><span>Brandy Allan</span><strong>+261 32 72 388
                04</strong><small @click.stop="copy('0327238804')">
                <Copy :size="14" /> Copier
              </small></button></div>
          <p class="fee-note">Les éventuels frais de retrait sont à votre charge. Indiquez le montant transféré. Ne
            communiquez jamais votre code PIN.</p>
          <div class="form-grid"><label class="field-label">Numéro émetteur<input class="text-input"
                v-model="form.sender" placeholder="Votre numéro Mobile Money"></label><label class="field-label">Montant
              transféré (Ar)<input class="text-input" v-model.number="form.declared" type="number"
                min="1"></label><label class="field-label span-two">Référence de transaction<input class="text-input"
                v-model="form.reference" required></label><label class="checkbox-field span-two"><input type="checkbox"
                v-model="form.accepted"> J’accepte les conditions de précommande et la politique de
              confidentialité.</label></div>
          <p v-if="error" class="error-message">{{ error }}</p>
          <div class="form-actions"><button class="button outline" @click="step = 2">
              <ArrowLeft :size="17" /> Coordonnées
            </button><button class="button primary" @click="submit">Envoyer ma précommande
              <ArrowRight :size="18" />
            </button></div>
        </section>
      </template>
    </main>
    <footer class="mini-footer">ANTANANARIVO · <a href="mailto:brandyratsimbaharison46@gmail.com">NOUS CONTACTER</a>
    </footer>
  </div>
</template>
