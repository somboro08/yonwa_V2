import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../services/artisan_finance_service.dart';
import 'experience_detail_screen.dart';

class ArtisanBalanceScreen extends StatefulWidget {
  const ArtisanBalanceScreen({super.key});
  @override
  State<ArtisanBalanceScreen> createState() => _ArtisanBalanceScreenState();
}

class _ArtisanBalanceScreenState extends State<ArtisanBalanceScreen> {
  late final ArtisanFinanceService _service;
  late Future<Map<String, dynamic>> _finance;
  int _tab = 1;

  @override
  void initState() {
    super.initState();
    _service = ArtisanFinanceService(Supabase.instance.client);
    _finance = _service.load();
  }

  void _reload() => setState(() => _finance = _service.load());

  String _money(Object? value) => '${NumberFormat('#,##0', 'fr_FR').format((value as num?)?.round() ?? 0)} FCFA';
  String _date(Object? value) => value == null ? '' : DateFormat('d MMM yyyy · HH:mm', 'fr_FR').format(DateTime.parse(value.toString()).toLocal());

  int _available(Map<String, dynamic> data) {
    final bookings = List<Map<String, dynamic>>.from(data['bookings'] as List);
    final links = List<Map<String, dynamic>>.from(data['links'] as List);
    final payouts = List<Map<String, dynamic>>.from(data['payouts'] as List);
    final refunds = List<Map<String, dynamic>>.from(data['refunds'] as List);
    final linkedIds = links.map((row) => row['booking_id'].toString()).toSet();
    final linkSales = links.where((row) => row['status'] == 'paid').fold<int>(0, (sum, row) => sum + ((row['amount_fcfa'] as num?)?.toInt() ?? 0));
    final wholeSales = bookings.where((row) => !linkedIds.contains(row['id'].toString()) && row['status'] == 'paid' && ['success', 'completed'].contains(row['payment_status'])).fold<int>(0, (sum, row) => sum + ((row['total_fcfa'] as num?)?.toInt() ?? 0));
    final paidOut = payouts.where((row) => ['requested', 'processing', 'paid'].contains(row['status'])).fold<int>(0, (sum, row) => sum + ((row['amount_fcfa'] as num?)?.toInt() ?? 0));
    final refunded = refunds.where((row) => row['status'] == 'completed').fold<int>(0, (sum, row) => sum + ((row['amount_fcfa'] as num?)?.toInt() ?? 0));
    return linkSales + wholeSales - paidOut - refunded;
  }

  Future<void> _withdraw(int available) async {
    final result = await showModalBottomSheet<_PayoutData>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PayoutSheet(maxAmount: available),
    );
    if (result == null) return;
    try {
      await _service.requestPayout(amount: result.amount, method: result.method, name: result.name, phone: result.phone, bank: result.bank, account: result.account);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Demande de retrait enregistrée.')));
      _reload();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Demande impossible : $error')));
    }
  }

  Future<void> _openExperience(String id) async {
    try {
      final row = await Supabase.instance.client.from('experiences').select().eq('id', id).single();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExperienceDetailScreen(experience: Experience.fromJson(row))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cette expérience n’est plus disponible.')));
    }
  }

  Future<void> _copyPaymentLink(Map<String, dynamic> link) async {
    final uri = Uri.https('yonwa.korogone.site', '/pay/${link['token']}');
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lien copié. Tu peux maintenant le partager au participant.')));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _finance,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
      if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Impossible de charger le solde : ${snapshot.error}', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton(onPressed: _reload, child: const Text('Réessayer'))])));
      final data = snapshot.data!;
      final bookings = List<Map<String, dynamic>>.from(data['bookings'] as List);
      final links = List<Map<String, dynamic>>.from(data['links'] as List);
      final payouts = List<Map<String, dynamic>>.from(data['payouts'] as List);
      final refunds = List<Map<String, dynamic>>.from(data['refunds'] as List);
      final available = _available(data);
      final due = bookings.where((booking) => booking['status'] != 'paid' && ['cash', 'espèces', 'especes', 'cash_on_site'].contains(booking['payment_method']?.toString().toLowerCase())).toList();
      return RefreshIndicator(onRefresh: () async => _reload(), child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
        Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xff172b45), Color(0xff315777)]), borderRadius: BorderRadius.circular(22)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('SOLDE DISPONIBLE', style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700)), const SizedBox(height: 8), Text(_money(available), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)), const SizedBox(height: 5), const Text('Recettes encaissées, remboursements et retraits réservés inclus.', style: TextStyle(color: Colors.white70, fontSize: 12)), const SizedBox(height: 16), FilledButton.tonal(onPressed: available > 0 ? () => _withdraw(available) : null, child: const Text('Demander un retrait'))])),
        const SizedBox(height: 18),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          _tabButton(0, 'Retraits'), const SizedBox(width: 8), _tabButton(1, 'Paiements & remboursements'), const SizedBox(width: 8), _tabButton(2, 'À encaisser'),
        ])),
        const SizedBox(height: 12),
        if (_tab == 0) ...payouts.map(_payoutCard),
        if (_tab == 1) ..._transactionCards(bookings, links, refunds),
        if (_tab == 2) ...due.map((booking) => _unpaidCard(booking, links)),
        if ((_tab == 0 && payouts.isEmpty) || (_tab == 1 && bookings.isEmpty && refunds.isEmpty) || (_tab == 2 && due.isEmpty)) const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: Text('Aucun élément à afficher.', style: TextStyle(color: Colors.grey)))),
      ]));
    },
  );

  Widget _tabButton(int index, String text) => ChoiceChip(label: Text(text), selected: _tab == index, onSelected: (_) => setState(() => _tab = index));

  Widget _payoutCard(Map<String, dynamic> row) => Card(margin: const EdgeInsets.only(bottom: 9), child: ListTile(title: Text('${_money(row['amount_fcfa'])} · ${row['payout_method'] == 'mobile_money' ? 'Mobile Money' : 'Compte bancaire'}'), subtitle: Text('${row['destination_name'] ?? ''} · ${_date(row['created_at'])}\n${row['destination_phone'] ?? row['destination_account'] ?? ''} ${row['provider_reference'] ?? ''}'), isThreeLine: true, trailing: _status(row['status'])));

  List<Widget> _transactionCards(List<Map<String, dynamic>> bookings, List<Map<String, dynamic>> links, List<Map<String, dynamic>> refunds) {
    final rows = <Map<String, dynamic>>[];
    final linkedIds = links.map((row) => row['booking_id'].toString()).toSet();
    for (final booking in bookings.where((row) => row['status'] == 'paid' && row['payment_status'] != 'simulated' && !linkedIds.contains(row['id'].toString()))) { rows.add({...booking, '_kind': 'payment', '_amount': booking['total_fcfa']}); }
    for (final link in links.where((row) => row['status'] == 'paid')) {
      final matches = bookings.where((row) => row['id'] == link['booking_id']).toList();
      if (matches.isNotEmpty) rows.add({...matches.first, ...link, '_kind': 'payment', '_amount': link['amount_fcfa']});
    }
    for (final refund in refunds) {
      final booking = refund['bookings'] is Map ? Map<String, dynamic>.from(refund['bookings'] as Map) : <String, dynamic>{};
      rows.add({...refund, 'experience_id': refund['experience_id'] ?? booking['experience_id'], 'experience_title': refund['experience_title'] ?? booking['experience_title'], '_kind': 'refund', '_amount': refund['amount_fcfa']});
    }
    rows.sort((a, b) => (b['created_at']?.toString() ?? '').compareTo(a['created_at']?.toString() ?? ''));
    return rows.map((row) {
      final reference = (row['provider_reference'] ?? row['kkiapay_transaction_id'] ?? row['id']).toString();
      return Card(margin: const EdgeInsets.only(bottom: 9), child: ListTile(onTap: () => _openExperience((row['experience_id'] ?? '').toString()), title: Text(row['_kind'] == 'refund' ? 'Remboursement · ${row['experience_title'] ?? 'Réservation'}' : (row['experience_title'] ?? 'Réservation').toString(), maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text('${_date(row['created_at'])}\nRéf. ${reference.substring(0, reference.length > 18 ? 18 : reference.length)}'), isThreeLine: true, trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text(_money(row['_amount']), style: TextStyle(fontWeight: FontWeight.w700, color: row['_kind'] == 'refund' ? Colors.red : AppColors.success)), _status(row['status'] ?? 'paid')])));
    }).toList();
  }

  Widget _unpaidCard(Map<String, dynamic> booking, List<Map<String, dynamic>> links) {
    final dueLinks = links.where((link) => link['booking_id'] == booking['id'] && link['status'] == 'pending').toList();
    return Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((booking['experience_title'] ?? 'Expérience').toString(), style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4), Text('${booking['full_name'] ?? 'Client'} · ${_money(booking['total_fcfa'])} · ${booking['participants']} participant(s)', style: const TextStyle(fontSize: 12, color: Colors.black54)), const Divider(height: 20), for (final link in dueLinks) ListTile(contentPadding: EdgeInsets.zero, title: Text('Participant ${link['participant_index']} · ${_money(link['amount_fcfa'])}'), subtitle: const Text('Paiement en attente'), trailing: IconButton(tooltip: 'Copier le lien', onPressed: () => _copyPaymentLink(link), icon: const Icon(Icons.link)), dense: true), if (dueLinks.isEmpty) const Text('Les liens de paiement sont déjà réglés.')])));
  }

  Widget _status(Object? value) { final status = value?.toString() ?? '—'; final label = {'requested': 'Demandé', 'processing': 'En cours', 'paid': 'Versé', 'completed': 'Terminé', 'rejected': 'Refusé', 'pending': 'En attente'}[status] ?? status; return Text(label, style: const TextStyle(fontSize: 11, color: AppColors.accentBlue)); }
}

class _PayoutData {
  final int amount; final String method; final String name; final String? phone; final String? bank; final String? account;
  const _PayoutData(this.amount, this.method, this.name, this.phone, this.bank, this.account);
}

class _PayoutSheet extends StatefulWidget {
  final int maxAmount;
  const _PayoutSheet({required this.maxAmount});
  @override
  State<_PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends State<_PayoutSheet> {
  final _amount = TextEditingController(); final _name = TextEditingController(); final _phone = TextEditingController(); final _bank = TextEditingController(); final _account = TextEditingController();
  String _method = 'mobile_money';
  @override
  void dispose() { _amount.dispose(); _name.dispose(); _phone.dispose(); _bank.dispose(); _account.dispose(); super.dispose(); }
  void _submit() {
    final amount = int.tryParse(_amount.text.trim()) ?? 0;
    if (amount < 1 || amount > widget.maxAmount || _name.text.trim().isEmpty || (_method == 'mobile_money' && _phone.text.trim().isEmpty) || (_method == 'bank_account' && (_bank.text.trim().isEmpty || _account.text.trim().isEmpty))) return;
    Navigator.of(context).pop(_PayoutData(amount, _method, _name.text.trim(), _method == 'mobile_money' ? _phone.text.trim() : null, _method == 'bank_account' ? _bank.text.trim() : null, _method == 'bank_account' ? _account.text.trim() : null));
  }
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, 18 + MediaQuery.of(context).viewInsets.bottom), child: ListView(shrinkWrap: true, children: [const Text('Demander un retrait', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)), const SizedBox(height: 16), TextField(controller: _amount, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Montant · disponible ${widget.maxAmount} FCFA')), TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nom du bénéficiaire')), const SizedBox(height: 10), DropdownButtonFormField<String>(value: _method, decoration: const InputDecoration(labelText: 'Destination'), items: const [DropdownMenuItem(value: 'mobile_money', child: Text('Mobile Money')), DropdownMenuItem(value: 'bank_account', child: Text('Compte bancaire'))], onChanged: (value) => setState(() => _method = value ?? 'mobile_money')), if (_method == 'mobile_money') TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Numéro Mobile Money')), if (_method == 'bank_account') ...[TextField(controller: _bank, decoration: const InputDecoration(labelText: 'Banque')), TextField(controller: _account, decoration: const InputDecoration(labelText: 'Numéro de compte'))], const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('La demande est enregistrée et l’équipe Yonwa confirme le reversement.', style: TextStyle(fontSize: 12, color: Colors.black54))), FilledButton(onPressed: _submit, child: const Text('Envoyer la demande'))]));
}
