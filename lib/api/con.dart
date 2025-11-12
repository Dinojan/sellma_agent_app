import 'dart:convert';

import 'package:http/http.dart' as http;

import '../hive/customer_prefs.dart';
import '../hive/loans_prefs.dart';

const String base_url = 'https://office.sellma.lk/api/';
// check server connection
Future<bool> checkServerConnection() async {
  try {
    final response = await http.get(Uri.parse("${base_url}api.php"));
    if (response.statusCode == 200) {
      return true;
    } else {
      return false;
    }
  } catch (e) {
    return false;
  }
}

// check mobile
Future<dynamic> checkMobile(String mobile) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {'action_type': 'CHECK_MOBILE', 'mobile': mobile};

    final response = await http.post(url, headers: headers, body: body);
    //print(response.body);
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);

      //print(responseData['otp']);
      if (responseData['status'] == 'success') {
        return {
          'status': 'success',
          'msg': responseData['msg'],
          'otp': responseData['otp'],
        };
      } else {
        return {
          'status': 'error',
          'message': responseData['errorMsg'] ?? 'Failed to checking mobile.',
          'data': null,
        };
      }
    } else {
      return {
        'status': 'error',
        'message':
        'Server error. Please try again later. Status code: ${response.statusCode}',
        'data': null,
      };
    }
  } catch (e) {
    return {
      'status': 'error',
      'message': 'Unable to connect to the server. Please try again later.',
      'data': null,
    };
  }
}

// get logged user
Future<dynamic> getUser(String mobile) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {'action_type': 'GET_USER_INFO', 'mobile': mobile};

    final response = await http.post(url, headers: headers, body: body);
    //print(response.body);
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);

      //print(responseData['otp']);
      if (responseData['status'] == 'success') {
        return {
          'status': 'success',
          'msg': responseData['msg'],
          'user': responseData['user'],
        };
      } else {
        return {
          'status': 'error',
          'message': responseData['errorMsg'] ?? 'Failed to get customer.',
          'data': null,
        };
      }
    } else {
      return {
        'status': 'error',
        'message':
        'Server error. Please try again later. Status code: ${response.statusCode}',
        'data': null,
      };
    }
  } catch (e) {
    return {
      'status': 'error',
      'message': 'Unable to connect to the server. Please try again later.',
      'data': null,
    };
  }
}

// get current loan info
Future<dynamic> getHomeInfo(String cId) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {'action_type': 'GET_HOME_INFO', 'u_id': cId};

    final response = await http.post(url, headers: headers, body: body);
    //print(response.body);
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);

      //print(responseData['otp']);
      if (responseData['status'] == 'success') {
        return {
          'status': 'success',
          'msg': responseData['msg'],
          'info': responseData['info'],
        };
      } else {
        return {
          'status': 'error',
          'message': responseData['errorMsg'] ?? 'Failed to get info.',
          'info': null,
        };
      }
    } else {
      return {
        'status': 'error',
        'message':
        'Server error. Please try again later. Status code: ${response.statusCode}',
        'info': null,
      };
    }
  } catch (e) {
    return {
      'status': 'error',
      'message': 'Unable to connect to the server. Please try again later.',
      'info': null,
    };
  }
}

// get resent payments
Future<dynamic> getResentPayments(String cId) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {'action_type': 'GET_RESENT_PAYMENTS', 'c_id': cId};

    final response = await http.post(url, headers: headers, body: body);
    //print(response.body);
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);

      //print(responseData['otp']);
      if (responseData['status'] == 'success') {
        return {
          'status': 'success',
          'msg': responseData['msg'],
          'payments': responseData['payments'],
        };
      } else {
        return {
          'status': 'error',
          'message': responseData['errorMsg'] ?? 'Failed to get payments.',
          'loan': null,
        };
      }
    } else {
      return {
        'status': 'error',
        'message':
        'Server error. Please try again later. Status code: ${response.statusCode}',
        'loan': null,
      };
    }
  } catch (e) {
    return {
      'status': 'error',
      'message': 'Unable to connect to the server. Please try again later.',
      'loan': null,
    };
  }
}

// get loans getLoans
Future<dynamic> getLoans(String cId) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {'action_type': 'GET_LOANS', 'u_id': cId};

    final response = await http.post(url, headers: headers, body: body);
    // print(response.body);
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);

      //print(responseData['otp']);
      if (responseData['status'] == 'success') {
        return {
          'status': 'success',
          'msg': responseData['msg'],
          'loans': responseData['loans'],
        };
      } else {
        return {
          'status': 'error',
          'message': responseData['errorMsg'] ?? 'Failed to get loans.',
          'loans': null,
        };
      }
    } else {
      return {
        'status': 'error',
        'message':
        'Server error. Please try again later. Status code: ${response.statusCode}',
        'loans': null,
      };
    }
  } catch (e) {
    return {
      'status': 'error',
      'message': 'Unable to connect to the server. Please try again later.',
      'loans': null,
    };
  }
}

// send payment
Future<dynamic> sendPay(String lId, String pay, String uId) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {'action_type': 'SEND_PAY', 'u_id': uId, 'lId': lId, 'pay': pay};

    final response = await http.post(url, headers: headers, body: body);
     print(body);
    if (response.statusCode == 200) {
      final responseData = json.decode(response.body);

      print(responseData);
      if (responseData['status'] == 'success') {
        return {
          'status': 'success',
          'msg': responseData['msg'],
        };
      } else {
        return {
          'status': 'error',
          'message': responseData['errorMsg'] ?? 'Failed to send pay.',
        };
      }
    } else {
      return {
        'status': 'error',
        'message':
        'Server error. Please try again later. Status code: ${response.statusCode}',
      };
    }
  } catch (e) {
    return {
      'status': 'error',
      'message': 'Unable to connect to the server. Please try again later.',
    };
  }
}

Future<dynamic> getAllCustomers(String uId) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {
      'action_type': 'GET_ALL_CUSTOMERS',
      'u_id': uId,
    };
    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['status'] == 'success') {
        final List customers = data['info'] ?? [];
        final List<Map<String, dynamic>> customerList = customers.cast<Map<String, dynamic>>();

        // SAVE TO HIVE
        await CustomerPrefs.saveCustomers(customerList);

        return {
          'status': 'success',
          'customers': customerList,
        };
      } else {
        return {
          'status': 'error',
          'message': data['errorMsg'] ?? 'Failed to load customers',
        };
      }
    } else {
      return {
        'status': 'error',
        'message': 'Server error: ${response.statusCode}',
      };
    }
  } catch (e) {
    // Try to return cached data on error
    final cached = await CustomerPrefs.getCustomers();
    if (cached.isNotEmpty) {
      return {
        'status': 'cached',
        'customers': cached,
        'message': 'Offline mode',
      };
    }
    return {
      'status': 'error',
      'message': 'No internet & no cache',
    };
  }
}

// Add this function in con.dart
Future<dynamic> getAllLoans(String uId) async {
  try {
    final url = Uri.parse("${base_url}app_agent.php");
    final headers = {'Content-Type': 'application/x-www-form-urlencoded'};
    final body = {
      'action_type': 'GET_LOANS',
      'u_id': uId,
    };

    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['status'] == 'success') {
        final List loans = data['loans'] ?? [];
        final List<Map<String, dynamic>> loanList = loans.cast<Map<String, dynamic>>();

        // SAVE TO HIVE
        await LoansPrefs.saveLoans(loanList);

        return {
          'status': 'success',
          'loans': loanList,
        };
      } else {
        return {
          'status': 'error',
          'message': data['errorMsg'] ?? 'Failed to load loans',
        };
      }
    } else {
      return {
        'status': 'error',
        'message': 'Server error: ${response.statusCode}',
      };
    }
  } catch (e) {
    final cached = await LoansPrefs.getLoans();
    if (cached.isNotEmpty) {
      return {
        'status': 'cached',
        'loans': cached,
        'message': 'Offline mode',
      };
    }
    return {
      'status': 'error',
      'message': 'No internet & no cache',
    };
  }
}