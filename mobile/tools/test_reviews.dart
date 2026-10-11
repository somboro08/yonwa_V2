import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  final envFile = File('.env');
  if (!await envFile.exists()) {
    print('? .env not found');
    return;
  }
  
  final lines = await envFile.readAsLines();
  String? url;
  String? anonKey;
  
  for (final line in lines) {
    if (line.startsWith('SUPABASE_URL=')) {
      url = line.substring('SUPABASE_URL=' + 0).split('=')[1].trim();
    } else if (line.startsWith('SUPABASE_ANON_KEY=')) {
      anonKey = line.substring('SUPABASE_ANON_KEY=' + 0).split('=')[1].trim();
    }
  }
  
  final lines2 = await envFile.readAsLines();
  for (final line in lines2) {
    final parts = line.split('=');
    if (parts.length >= 2) {
      final key = parts[0].trim();
      final val = parts.sublist(1).join('=').trim();
      if (key == 'SUPABASE_URL') url = val;
      if (key == 'SUPABASE_ANON_KEY') anonKey = val;
    }
  }

  if (url == null || anonKey == null) {
    print('URL: \, AnonKey: \');
    print('? URL or Anon Key missing');
    return;
  }
  
  print('Connecting to \...');
  await Supabase.initialize(url: url, anonKey: anonKey);
  final client = Supabase.instance.client;
  
  try {
    print('Querying reviews...');
    final response = await client
        .from('reviews')
        .select('*, profiles!reviews_user_id_fkey(display_name, avatar_url)')
        .limit(5);
    print('? Query successful!');
    print(response);
  } catch (e) {
    print('? Query failed: \');
  }
  
  exit(0);
}
