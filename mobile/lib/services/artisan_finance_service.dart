import 'package:supabase_flutter/supabase_flutter.dart';

class ArtisanFinanceService {
  final SupabaseClient client;
  ArtisanFinanceService(this.client);

  Future<Map<String, dynamic>> load() async {
    final userId = client.auth.currentUser!.id;
    final bookings = await client.from('bookings')
        .select('id,experience_id,experience_title,experience_image_url,user_id,full_name,phone,participants,date,total_fcfa,status,payment_method,payment_status,kkiapay_transaction_id,created_at,experiences!inner(guide_id)')
        .eq('experiences.guide_id', userId).order('created_at', ascending: false);
    final ids = (bookings as List).map((row) => row['id'] as String).toList();
    final links = ids.isEmpty ? <dynamic>[] : await client.from('booking_payment_links')
        .select('id,booking_id,participant_index,token,amount_fcfa,status,payer_user_id,paid_at')
        .inFilter('booking_id', ids).order('participant_index');
    final payouts = await client.from('artisan_payout_requests').select().eq('artisan_id', userId).order('created_at', ascending: false);
    final refunds = await client.from('booking_refunds').select('*,bookings(experience_id,experience_title)').eq('artisan_id', userId).order('created_at', ascending: false);
    return {
      'bookings': List<Map<String, dynamic>>.from(bookings),
      'links': List<Map<String, dynamic>>.from(links),
      'payouts': List<Map<String, dynamic>>.from(payouts),
      'refunds': List<Map<String, dynamic>>.from(refunds),
    };
  }

  Future<void> requestPayout({required int amount, required String method, required String name, String? phone, String? bank, String? account}) async {
    await client.rpc('request_artisan_payout', params: {
      'p_amount_fcfa': amount,
      'p_method': method,
      'p_destination_name': name,
      'p_destination_phone': phone,
      'p_destination_bank': bank,
      'p_destination_account': account,
    });
  }
}
