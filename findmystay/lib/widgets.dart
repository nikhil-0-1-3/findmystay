import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'location.dart';
import 'models.dart';
import 'screens/auth_screen.dart';
import 'screens/list_property_screen.dart';
import 'services.dart';
import 'theme.dart';

const kPlayUrl =
    'https://play.google.com/store/apps/details?id=app.onestep.mobile';
const kSupportEmail = 'support@1nestep.app';
const kPrivacyUrl = 'https://1nestep.app/privacy-policy';

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

Future<bool> requireAuth(BuildContext c, [String why = 'continue']) async {
  if (!Svc.isGuest) return true;
  final go = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      title: const Text('Sign in required'),
      content: Text('Create a free account to $why.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Not now')),
        TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Sign in')),
      ],
    ),
  );
  if (go == true && c.mounted) {
    await Navigator.push(
        c, MaterialPageRoute(builder: (_) => const AuthScreen()));
  }
  return !Svc.isGuest;
}

Future<void> openListProperty(BuildContext c, {Property? edit}) async {
  if (!await requireAuth(c, 'list your property') || !c.mounted) return;
  await Svc.reloadUser();
  if (!Svc.isVerified) {
    if (!c.mounted) return;
    final resend = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Verify your email'),
        content: Text(
            'To keep listings trustworthy, please verify ${Svc.me?.email ?? 'your email'} first. We sent you a link when you signed up.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('OK')),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Resend link')),
        ],
      ),
    );
    if (resend == true) {
      await Svc.resendVerification();
      if (c.mounted) toast(c, 'Verification email sent.');
    }
    return;
  }
  if (c.mounted) {
    Navigator.push(
        c, MaterialPageRoute(builder: (_) => ListPropertyScreen(edit: edit)));
  }
}

Future<bool> confirmDialog(BuildContext c, String title, String body,
        [String ok = 'Yes']) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(ok))
        ],
      ),
    ) ??
    false;

Future<void> reportDialog(BuildContext c, String type, String targetId) async {
  if (!await requireAuth(c, 'report content')) return;
  if (!c.mounted) return;
  const reasons = [
    'Spam or fake',
    'Inappropriate content',
    'Scam / asks for money',
    'Wrong information',
    'Harassment'
  ];
  final r = await showDialog<String>(
    context: c,
    builder: (d) => SimpleDialog(
      title: const Text('Report'),
      children: [
        for (final x in reasons)
          SimpleDialogOption(
              onPressed: () => Navigator.pop(d, x), child: Text(x))
      ],
    ),
  );
  if (r == null) return;
  try {
    await Svc.report(type, targetId, r);
    if (c.mounted) toast(c, 'Thanks — our team will review this.');
  } catch (_) {
    if (c.mounted) toast(c, 'Could not send report.');
  }
}

/// Asks for GPS, shows what happened, and offers settings when blocked.
Future<void> useMyLocation(BuildContext c) async {
  final r = await locate();
  if (!c.mounted) return;
  switch (r) {
    case LocResult.ok:
      toast(c, 'Showing stays near you');
    case LocResult.serviceOff:
      toast(c, 'Turn on location services to find nearby stays.');
      Geolocator.openLocationSettings();
    case LocResult.denied:
      toast(c, 'Location permission denied.');
    case LocResult.deniedForever:
      toast(c, 'Enable location for Nesta in app settings.');
      Geolocator.openAppSettings();
    case LocResult.error:
      toast(c, 'Could not get your location. Try again.');
  }
}

class PropertyImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  const PropertyImage(this.url, {super.key, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) => (url == null || url!.isEmpty)
      ? Image.asset('assets/images/property_hero.png', fit: fit)
      : CachedNetworkImage(
          imageUrl: url!,
          fit: fit,
          placeholder: (_, __) => Container(color: kField),
          errorWidget: (_, __, ___) => Container(
              color: kField,
              child: const Icon(Icons.broken_image, color: kGrey)));
}

class Avatar extends StatelessWidget {
  final String url, name;
  final double size;
  const Avatar(this.url, this.name, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: url.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => _initial())
              : _initial(),
        ),
      );
  Widget _initial() => Container(
      color: kMintBg,
      alignment: Alignment.center,
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
          style: TextStyle(
              color: kDark,
              fontWeight: FontWeight.w800,
              fontSize: size * .42)));
}

class SaveButton extends StatelessWidget {
  final Property p;
  const SaveButton(this.p, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: Svc.isGuest ? null : Svc.isSaved(p.id),
        builder: (c, s) {
          final saved = s.data?.exists == true;
          return GestureDetector(
            onTap: () async {
              if (await requireAuth(context, 'save properties')) {
                await Svc.toggleSave(p, !saved);
              }
            },
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: Icon(saved ? Icons.favorite : Icons.favorite_border,
                  size: 19, color: saved ? Colors.red : kInk),
            ),
          );
        },
      );
}

class PropertyCard extends StatelessWidget {
  final Property p;
  final VoidCallback onTap;
  const PropertyCard(this.p, {super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 180,
          margin: const EdgeInsets.only(bottom: 14),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18)),
          child: Stack(fit: StackFit.expand, children: [
            PropertyImage(p.photos.isEmpty ? null : p.photos.first),
            if (p.verified)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: kTeal, borderRadius: BorderRadius.circular(8)),
                  child: const Row(children: [
                    Icon(Icons.verified, color: Colors.white, size: 13),
                    SizedBox(width: 4),
                    Text('Verified',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            Positioned(top: 10, right: 10, child: SaveButton(p)),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          ValueListenableBuilder<Pos?>(
                            valueListenable: userPos,
                            builder: (_, pos, __) {
                              final d = p.distanceFrom(pos);
                              final dist = d == null
                                  ? ''
                                  : ' • ${d < 1 ? '${(d * 1000).round()} m' : '${d.toStringAsFixed(1)} km'}';
                              return Text('${p.type} • ${p.locality}$dist',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11, color: kGrey));
                            },
                          ),
                        ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('₹${p.rent}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: kDark)),
                    if (p.reviewCount > 0)
                      Row(children: [
                        const Icon(Icons.star, size: 13, color: Colors.amber),
                        Text(' ${p.rating.toStringAsFixed(1)}',
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                  ]),
                ]),
              ),
            ),
          ]),
        ),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const EmptyState(this.icon, this.text,
      {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 52, color: kMint),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kGrey, height: 1.4)),
            if (action != null) ...[
              const SizedBox(height: 14),
              SizedBox(
                  width: 220,
                  child: PrimaryButton(action!, arrow: false, onTap: onAction)),
            ],
          ]),
        ),
      );
}

Widget tf(TextEditingController c, String label,
        {TextInputType? kb,
        int lines = 1,
        bool obscure = false,
        String? prefix}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        keyboardType: kb,
        maxLines: lines,
        obscureText: obscure,
        decoration: InputDecoration(
          labelText: label,
          prefixText: prefix,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE4E9EC))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE4E9EC))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: kTeal, width: 1.6)),
        ),
      ),
    );

/// Guest placeholder used on tabs that need an account.
class GuestPrompt extends StatelessWidget {
  final String text;
  const GuestPrompt(this.text, {super.key});
  @override
  Widget build(BuildContext context) => EmptyState(Icons.lock_outline, text,
      action: 'Sign in / Sign up',
      onAction: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => const AuthScreen())));
}

/// Login + verified-email gate used before publishing anything public.
Future<bool> canPublish(BuildContext c, String what) async {
  if (!await requireAuth(c, what) || !c.mounted) return false;
  await Svc.reloadUser();
  if (Svc.isVerified) return true;
  if (!c.mounted) return false;
  final resend = await confirmDialog(
      c,
      'Verify your email',
      'To keep Nesta trustworthy, please verify ${Svc.me?.email ?? 'your email'} first.',
      'Resend link');
  if (resend) {
    await Svc.resendVerification();
    if (c.mounted) toast(c, 'Verification email sent.');
  }
  return false;
}
