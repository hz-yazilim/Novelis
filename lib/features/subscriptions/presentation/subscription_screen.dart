import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/backend/supabase_auth_service.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  static const _productIds = <String>{
    'novelis_pro_monthly',
    'novelis_pro_yearly',
  };

  final _store = InAppPurchase.instance;
  final _auth = SupabaseAuthService();
  final Set<String> _processingTokens = {};

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  List<ProductDetails> _products = [];
  Map<String, dynamic>? _entitlement;
  bool _isAvailable = false;
  bool _isLoading = true;
  bool _isPurchasing = false;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    _purchaseSubscription = _store.purchaseStream.listen(
      _onPurchaseUpdates,
      onError: (Object error) {
        if (mounted) setState(() => _error = 'Satın alma akışı hatası: $error');
      },
    );
    _loadProducts();
  }

  @override
  void dispose() {
    _purchaseSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final available = await _store.isAvailable();
      if (!available) {
        if (mounted) {
          setState(() {
            _isAvailable = false;
            _products = [];
            _isLoading = false;
            _error = 'Google Play ödeme hizmeti şu anda kullanılamıyor.';
          });
        }
        return;
      }

      final response = await _store.queryProductDetails(_productIds);
      if (!mounted) return;
      setState(() {
        _isAvailable = true;
        _products = response.productDetails;
        _isLoading = false;
        if (response.error != null) {
          _error = response.error!.message;
        } else if (response.notFoundIDs.isNotEmpty ||
            response.productDetails.isEmpty) {
          _error =
              'Pro ürünleri Google Play Console üzerinde bulunamadı. Ürün kimliklerini, abonelik temel planlarını ve test yayınını kontrol et.';
        }
      });
      await _refreshEntitlement();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Abonelik bilgileri yüklenemedi: $error';
      });
    }
  }

  Future<void> _refreshEntitlement() async {
    if (!_auth.isConfigured || !_auth.isSignedIn) {
      if (mounted) setState(() => _entitlement = null);
      return;
    }
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      final result = await Supabase.instance.client
          .from('novelis_entitlements')
          .select()
          .eq('owner_id', user.id)
          .maybeSingle();
      if (mounted) setState(() => _entitlement = result);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Abonelik durumu okunamadı: $error');
      }
    }
  }

  bool get _hasActivePro {
    final expiryValue = _entitlement?['expires_at'];
    if (expiryValue is! String) return false;
    final expiry = DateTime.tryParse(expiryValue);
    if (expiry == null || !expiry.isAfter(DateTime.now())) return false;
    return [
      'SUBSCRIPTION_STATE_ACTIVE',
      'SUBSCRIPTION_STATE_IN_GRACE_PERIOD',
      'SUBSCRIPTION_STATE_CANCELED',
    ].contains(_entitlement?['subscription_state']);
  }

  Future<void> _signIn() async {
    try {
      await _auth.signInWithGoogle();
      if (!mounted) return;
      setState(() {
        _message =
            'Google girişini tamamla. Ardından “Yenile” düğmesine dokun.';
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Giriş başlatılamadı: $error');
    }
  }

  Future<void> _buy(ProductDetails product) async {
    if (_isPurchasing) return;
    if (!_auth.isConfigured) {
      setState(() => _error = 'Önce Supabase bağlantı ayarları yapılmalı.');
      return;
    }
    if (!_auth.isSignedIn) {
      await _signIn();
      return;
    }

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() {
      _isPurchasing = true;
      _error = null;
      _message = 'Google Play satın alma ekranı açılıyor…';
    });

    try {
      final started = await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product,
          applicationUserName: user.id,
        ),
      );
      if (!started && mounted) {
        setState(() {
          _isPurchasing = false;
          _error = 'Satın alma başlatılamadı. Google Play hesabını kontrol et.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isPurchasing = false;
          _error = 'Satın alma başlatılamadı: $error';
        });
      }
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          if (mounted) {
            setState(() {
              _isPurchasing = true;
              _message = 'Satın alma Google Play tarafından onaylanıyor…';
              _error = null;
            });
          }
          break;
        case PurchaseStatus.error:
          if (mounted) {
            setState(() {
              _isPurchasing = false;
              _error = purchase.error?.message ?? 'Satın alma başarısız oldu.';
            });
          }
          break;
        case PurchaseStatus.canceled:
          if (mounted) {
            setState(() {
              _isPurchasing = false;
              _message = 'Satın alma iptal edildi.';
            });
          }
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyPurchase(purchase);
          break;
      }
    }
  }

  Future<void> _verifyPurchase(PurchaseDetails purchase) async {
    final token = purchase.verificationData.serverVerificationData;
    if (token.isEmpty || !_auth.isSignedIn || !_auth.isConfigured) {
      if (mounted) {
        setState(() {
          _isPurchasing = false;
          _error = 'Satın alma doğrulanamadı. Girişini ve bağlantını kontrol et.';
        });
      }
      return;
    }
    if (!_processingTokens.add(token)) return;

    try {
      final response = await Supabase.instance.client.functions.invoke(
        'verify-play-subscription',
        body: {
          'productId': purchase.productID,
          'purchaseToken': token,
        },
      );
      final data = response.data;
      if (response.status < 200 ||
          response.status >= 300 ||
          data is! Map ||
          data['active'] != true) {
        throw StateError(
          data is Map
              ? (data['error']?.toString() ?? 'Abonelik doğrulanamadı.')
              : 'Abonelik doğrulanamadı.',
        );
      }

      if (purchase.pendingCompletePurchase) {
        await _store.completePurchase(purchase);
      }
      await _refreshEntitlement();
      if (mounted) {
        setState(() {
          _isPurchasing = false;
          _message = 'Novelis Pro hesabında etkinleştirildi.';
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isPurchasing = false;
          _error = 'Satın alma sunucuda doğrulanamadı: $error';
        });
      }
    } finally {
      _processingTokens.remove(token);
    }
  }

  Future<void> _restorePurchases() async {
    if (!_auth.isConfigured) {
      setState(() => _error = 'Önce Supabase bağlantı ayarları yapılmalı.');
      return;
    }
    if (!_auth.isSignedIn) {
      await _signIn();
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() {
      _isPurchasing = true;
      _message = 'Önceki satın almalar kontrol ediliyor…';
      _error = null;
    });
    try {
      await _store.restorePurchases(applicationUserName: user.id);
      await _refreshEntitlement();
      if (mounted) {
        setState(() {
          _isPurchasing = false;
          _message = 'Geri yükleme isteği tamamlandı. Abonelik durumu yenilendi.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isPurchasing = false;
          _error = 'Satın almalar geri yüklenemedi: $error';
        });
      }
    }
  }

  ProductDetails? _product(String id) {
    for (final product in _products) {
      if (product.id == id) return product;
    }
    return null;
  }

  Widget _productCard({
    required String productId,
    required String fallbackTitle,
    required String description,
  }) {
    final product = _product(productId);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              product?.title ?? fallbackTitle,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(description),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    product?.price ?? 'Google Play fiyatı bekleniyor',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                FilledButton(
                  onPressed: product == null || _isPurchasing || !_auth.isConfigured
                      ? null
                      : () => _buy(product),
                  child: Text(_hasActivePro ? 'Planı değiştir' : 'Pro ol'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _auth.isSignedIn;
    final expiryValue = _entitlement?['expires_at'];
    final expiry = expiryValue is String
        ? DateTime.tryParse(expiryValue)?.toLocal()
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Novelis Pro'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _isLoading || _isPurchasing ? null : _loadProducts,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _hasActivePro
                                  ? Icons.workspace_premium_rounded
                                  : Icons.auto_awesome_rounded,
                              color: const Color(0xFFC7A66A),
                              size: 30,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _hasActivePro ? 'Pro etkin' : 'Ücretsiz plan',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _hasActivePro
                              ? 'Abonelik bitişi: ' +
                                  (expiry == null
                                      ? 'bilinmiyor'
                                      : MaterialLocalizations.of(context)
                                          .formatMediumDate(expiry))
                              : 'Ücretsiz planda varsayılan günlük 10, Pro planda varsayılan günlük 100 AI isteği.',
                        ),
                        if (!signedIn && _auth.isConfigured) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _signIn,
                            icon: const Icon(Icons.login_rounded),
                            label: const Text('Google ile giriş yap'),
                          ),
                        ],
                        if (!_auth.isConfigured) ...[
                          const SizedBox(height: 10),
                          const Text(
                            'Satın alma için önce Supabase ve Google OAuth bağlantısı kurulmalı.',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Pro planını seç',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                _productCard(
                  productId: 'novelis_pro_monthly',
                  fallbackTitle: 'Pro · Aylık',
                  description: 'Varsayılan günlük 100 AI isteği. Fiyat ve dönem Google Play tarafından gösterilir.',
                ),
                _productCard(
                  productId: 'novelis_pro_yearly',
                  fallbackTitle: 'Pro · Yıllık',
                  description: 'Her gün 100 AI isteği. Fiyat Google Play tarafından gösterilir.',
                ),
                if (_products.isEmpty && !_isAvailable)
                  const Text('Google Play abonelik ürünleri şu anda yüklenemedi.'),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _isPurchasing ? null : _restorePurchases,
                  icon: const Icon(Icons.restore_rounded),
                  label: const Text('Satın almaları geri yükle'),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _message!,
                    style: TextStyle(color: Theme.of(context).colorScheme.primary),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  'Aylık ve yıllık abonelikler Google Play üzerinden tahsil edilir ve yönetilir. Satın almadan önce mağazanın gösterdiği fiyatı ve yenileme dönemini kontrol et. Satın alma yalnızca sunucu doğrulamasından sonra Pro yetkisi kazandırır.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}
