import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

class RazorpayCheckoutService {
  Razorpay? _razorpay;

  void openCheckout({
    required String keyId,
    required String orderId,
    required int amountInPaise,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
    required String description,
    required void Function(PaymentSuccessResponse response) onSuccess,
    required void Function(PaymentFailureResponse response) onFailure,
    void Function(ExternalWalletResponse response)? onExternalWallet,
  }) {
    dispose();
    _razorpay = Razorpay();

    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse res) {
      onSuccess(res);
    });
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse res) {
      onFailure(res);
    });
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse res) {
      onExternalWallet?.call(res);
    });

    final options = <String, dynamic>{
      'key': keyId,
      'amount': amountInPaise,
      'currency': 'INR',
      'name': 'RideFlow India',
      'description': description,
      'order_id': orderId,
      'prefill': {
        'name': customerName,
        'email': customerEmail,
        'contact': customerPhone,
      },
      'method': {
        'upi': true,
        'card': true,
        'netbanking': true,
        'wallet': true,
      },
      'theme': {
        'color': '#0F294A',
      },
    };

    try {
      _razorpay!.open(options);
    } catch (e) {
      debugPrint('Razorpay launch error: $e');
      onFailure(PaymentFailureResponse(1, 'Unable to open Razorpay checkout: $e', null));
    }
  }

  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
  }
}
