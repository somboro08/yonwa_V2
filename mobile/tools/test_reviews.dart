import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  final envFile = File('.env');
  if (!await envFile.exists()) {
    stderr.writeln('.env not found');
    return;
  }

  String? url;
  String? anonKey;

  for (final line in await envFile.readAsLines()) {
    final separator = line.indexOf('=');
    if (separator < 0) continue;

    final key = line.substring(0, separator).trim();
    final value = line.substring(separator + 1).trim();

    if (key == 'SUPABASE_URL') url = value;
    if (key == 'SUPABASE_ANON_KEY') anonKey = value;
  }

  if (url == null || anonKey == null) {
    stderr.writeln('SUPABASE_URL or SUPABASE_ANON_KEY is missing');
    return;
  }

  await Supabase.initialize(url: url, anonKey: anonKey);
  final client = Supabase.instance.client;

  try {
    stdout.writeln('Querying reviews...');
    final response = await client
        .from('reviews')
        .select('*, profiles!reviews_user_id_fkey(display_name, avatar_url)')
        .limit(5);
    stdout.writeln('Query successful!');
    stdout.writeln(response);
  } catch (error) {
    stderr.writeln('Query failed: $error');
    exitCode = 1;
  }
}
