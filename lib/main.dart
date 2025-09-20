import 'dart:async';
import 'package:flutter/material.dart';

// --- CONSTANTS ---
const int MAX_BOOKINGS_PER_WINDOW = 3;
const int BOOKING_WINDOW_IN_MINUTES = 15;
const int RESERVATION_DURATION_IN_MINUTES = 15;

// NEW: Integer codes for parking statuses for efficiency and clarity.
const int STATUS_EMPTY = 0;
const int STATUS_OCCUPIED = 1;
const int STATUS_RESERVED = 2;
const int STATUS_USER_BOOKED = 3;


void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Parking',
      theme: ThemeData(
        fontFamily: 'Roboto',
        brightness: Brightness.light,
        primarySwatch: Colors.indigo,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: const ParkingHomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class ParkingHomePage extends StatefulWidget {
  const ParkingHomePage({super.key});

  @override
  State<ParkingHomePage> createState() => _ParkingHomePageState();
}

class _ParkingHomePageState extends State<ParkingHomePage> {
  // MODIFIED: The map now uses <String, int> for statuses.
  Map<String, int> parkingData = {
    'A1': STATUS_EMPTY,     'A2': STATUS_OCCUPIED,  'A3': STATUS_EMPTY,    'A4': STATUS_RESERVED,
    'B1': STATUS_OCCUPIED,  'B2': STATUS_OCCUPIED,  'B3': STATUS_EMPTY,    'B4': STATUS_EMPTY,
    'C1': STATUS_EMPTY,     'C2': STATUS_RESERVED,  'C3': STATUS_OCCUPIED, 'C4': STATUS_EMPTY,
  };

  String? userBookedSlotId;
  DateTime? bookingTime;
  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  final List<DateTime> _bookingTimestamps = [];

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }
  
  // MODIFIED: Logic now uses integer status codes.
  void _onSlotTapped(String slotId) {
    int status = parkingData[slotId]!;
    switch (status) {
      case STATUS_EMPTY:
        final cutoffTime = DateTime.now().subtract(const Duration(minutes: BOOKING_WINDOW_IN_MINUTES));
        _bookingTimestamps.removeWhere((timestamp) => timestamp.isBefore(cutoffTime));

        if (_bookingTimestamps.length >= MAX_BOOKINGS_PER_WINDOW) {
          _showRateLimitDialog();
          return;
        }
        
        if (userBookedSlotId != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('You already have an active booking.'), backgroundColor: Colors.orange),
          );
          return;
        }
        _showBookingConfirmationDialog(slotId);
        break;
      case STATUS_USER_BOOKED:
        _showBookingDetailsDialog();
        break;
      case STATUS_OCCUPIED:
      case STATUS_RESERVED:
        _showUnavailableDialog(status);
        break;
    }
  }

  // MODIFIED: Updates the map with an integer status code.
  void _showBookingConfirmationDialog(String slotId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Booking'),
        content: Text('Do you want to book parking slot $slotId?'),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(context).pop(),
          ),
          ElevatedButton(
            child: const Text('Book Now'),
            onPressed: () {
              setState(() {
                _bookingTimestamps.add(DateTime.now());
                parkingData[slotId] = STATUS_USER_BOOKED; // Use integer constant
                bookingTime = DateTime.now();
                _findUserBooking();
                _startReservationTimer();
              });
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                // MODIFIED: Dynamic message based on your constant
                SnackBar(content: Text('Slot booked! You have $RESERVATION_DURATION_IN_MINUTES minutes to park.'), backgroundColor: Colors.green),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showRateLimitDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Booking Limit Reached'),
        content: const Text(
          'You have made the maximum number of bookings allowed in the last $BOOKING_WINDOW_IN_MINUTES minutes. Please try again later.',
        ),
        actions: [
          TextButton(
            child: const Text('OK'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
  
  void _startReservationTimer() {
    _remainingSeconds = RESERVATION_DURATION_IN_MINUTES * 60;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        } else {
          _cancelReservation(isAuto: true);
        }
      });
    });
  }

  // MODIFIED: Updates the map with an integer status code.
  void _cancelReservation({bool isAuto = false}) {
    _countdownTimer?.cancel();
    if (userBookedSlotId != null) {
      setState(() {
        parkingData[userBookedSlotId!] = STATUS_EMPTY; // Use integer constant
        _findUserBooking();
      });
      final message = isAuto ? 'Reservation for slot $userBookedSlotId expired.' : 'Booking for slot $userBookedSlotId cancelled.';
      final color = isAuto ? Colors.red : Colors.grey[700];
      ScaffoldMessenger.of(context).showSnackBar( SnackBar(content: Text(message), backgroundColor: color), );
    }
  }

  // MODIFIED: Finds booking using an integer status code.
  void _findUserBooking() {
    try {
      userBookedSlotId = parkingData.entries.firstWhere((entry) => entry.value == STATUS_USER_BOOKED).key;
    } catch (e) {
      userBookedSlotId = null;
      bookingTime = null;
      _countdownTimer?.cancel();
    }
  }

  // NEW: Helper to convert status code to a readable string for dialogs.
  String _statusToString(int status) {
    switch (status) {
      case STATUS_OCCUPIED:
        return 'Occupied';
      case STATUS_RESERVED:
        return 'Reserved';
      default:
        return 'Unavailable';
    }
  }

  // MODIFIED: Uses the helper to show a readable status.
  void _showUnavailableDialog(int status) {
    showDialog( context: context, builder: (context) => AlertDialog( title: const Text('Slot Not Available'), content: Text('This slot is currently marked as "${_statusToString(status)}" and cannot be booked.'), actions: [ TextButton( child: const Text('OK'), onPressed: () => Navigator.of(context).pop(), ), ], ), );
  }

  void _showBookingDetailsDialog() {
    final String formattedTime = bookingTime != null ? '${bookingTime!.hour.toString().padLeft(2, '0')}:${bookingTime!.minute.toString().padLeft(2, '0')}' : 'N/A';
    showDialog( context: context, builder: (BuildContext context) { return AlertDialog( title: Text('Booking Details: Slot $userBookedSlotId'), content: SingleChildScrollView( child: ListBody( children: <Widget>[ _buildDetailRow('Status:', 'Reserved'), _buildDetailRow('Vehicle No:', 'TN-38-5678'), _buildDetailRow('Booked At:', formattedTime), _buildDetailRow('Duration:', '$RESERVATION_DURATION_IN_MINUTES min reservation'), ], ), ), actions: <Widget>[ TextButton( child: const Text('Close'), onPressed: () => Navigator.of(context).pop(), ), ], ); }, );
  }

  Widget _buildDetailRow(String title, String value) {
    return Padding( padding: const EdgeInsets.symmetric(vertical: 4.0), child: Row( mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [ Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), Text(value), ], ), );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[200],
      appBar: AppBar(
        // MODIFIED: AppBar color and title style updated.
        title: const Text('Smart Parking Map', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Colors.red.shade600,
        elevation: 4.0,
      ),
      body: Column(
        children: [
          _buildLegend(),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: parkingData.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount( crossAxisCount: 4, crossAxisSpacing: 12.0, mainAxisSpacing: 12.0, childAspectRatio: 1.6, ),
              itemBuilder: (BuildContext context, int index) {
                String slotId = parkingData.keys.elementAt(index);
                int status = parkingData.values.elementAt(index); // Status is now an int
                return ParkingSlot( slotId: slotId, status: status, onTap: () => _onSlotTapped(slotId), );
              },
            ),
          ),
          if (userBookedSlotId != null) _buildBookingActions(),
        ],
      ),
    );
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _buildBookingActions() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration( color: Colors.white, boxShadow: [ BoxShadow( color: Colors.black.withOpacity(0.1), spreadRadius: 0, blurRadius: 10, offset: const Offset(0, -5), ), ], borderRadius: const BorderRadius.only( topLeft: Radius.circular(24), topRight: Radius.circular(24), ), ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text( 'Time Left: ${_formatDuration(_remainingSeconds)}', textAlign: TextAlign.center, style: TextStyle( fontSize: 24, fontWeight: FontWeight.bold, color: _remainingSeconds < 10 ? Colors.red.shade700 : Colors.indigo.shade800, ), ),
          const SizedBox(height: 8),
          Text( 'Your Booking: Slot $userBookedSlotId', textAlign: TextAlign.center, style: const TextStyle( fontSize: 16, color: Colors.grey, ), ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded( child: OutlinedButton.icon( icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel'), onPressed: () => _cancelReservation(), style: OutlinedButton.styleFrom( foregroundColor: Colors.red.shade700, side: BorderSide(color: Colors.red.shade700), padding: const EdgeInsets.symmetric(vertical: 12), ), ), ),
              const SizedBox(width: 12),
              Expanded( child: ElevatedButton.icon( icon: const Icon(Icons.article), label: const Text('View Details'), onPressed: _showBookingDetailsDialog, style: ElevatedButton.styleFrom( backgroundColor: Colors.indigo.shade600, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), ), ), ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Padding( padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0), child: Wrap( spacing: 16.0, runSpacing: 8.0, alignment: WrapAlignment.center, children: [ _legendItem(Colors.green, 'Available'), _legendItem(Colors.grey.shade600, 'Occupied'), _legendItem(Colors.red.shade400, 'Reserved'), _legendItem(Colors.blue.shade400, 'Your Booking'), ], ), );
  }

  Widget _legendItem(Color color, String text) {
    return Row(mainAxisSize: MainAxisSize.min, children: [ Container(width: 16, height: 16, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 6), Text(text, style: const TextStyle(fontSize: 14)), ]);
  }
}

// MODIFIED: ParkingSlot now accepts an integer for its status.
class ParkingSlot extends StatelessWidget {
  final String slotId;
  final int status; // Changed from String to int
  final VoidCallback onTap;
  const ParkingSlot({ super.key, required this.slotId, required this.status, required this.onTap, });

  ({Color color, IconData icon}) _getStatusConfig() {
    // MODIFIED: Switch case now uses integer constants.
    switch (status) { 
      case STATUS_OCCUPIED: return (color: Colors.grey.shade600, icon: Icons.directions_car_filled); 
      case STATUS_EMPTY: return (color: Colors.green, icon: Icons.check_circle_outline); 
      case STATUS_RESERVED: return (color: Colors.red.shade400, icon: Icons.lock_clock); 
      case STATUS_USER_BOOKED: return (color: Colors.blue.shade400, icon: Icons.person_pin); 
      default: return (color: Colors.white, icon: Icons.help_outline); 
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final config = _getStatusConfig();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.0),
      child: Container(
        decoration: BoxDecoration( gradient: LinearGradient( colors: [config.color.withOpacity(0.7), config.color], begin: Alignment.topLeft, end: Alignment.bottomRight, ), borderRadius: BorderRadius.circular(12.0), boxShadow: [ BoxShadow( color: Colors.black.withOpacity(0.25), spreadRadius: 1, blurRadius: 5, offset: const Offset(0, 3), ), ], ),
        child: Column( mainAxisAlignment: MainAxisAlignment.center, children: [ Icon(config.icon, color: Colors.white, size: 28), const SizedBox(height: 4), Text( slotId, style: const TextStyle( color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18, shadows: [ Shadow(blurRadius: 2.0, color: Colors.black45, offset: Offset(1.0, 1.0)), ], ), ), ], ),
      ),
    );
  }
}