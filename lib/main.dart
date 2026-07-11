import 'package:flutter/material.dart';               //  Import du framework Flutter pour construire l'interface graphique.
import 'package:sip_ua/sip_ua.dart';                  //  Bibliothèque SIP pour la VoIP avec WebRTC.
import 'dart:async';                                  //  Pour gérer les délais (Timer, Future, etc.).
import 'package:uuid/uuid.dart';                      //  Pour générer des UUID (identifiants uniques).
import 'package:flutter_webrtc/flutter_webrtc.dart';  //  Gestion de l'audio/vidéo via WebRTC.


void main() {
  runApp(SoftphoneApp()); // Lance l’application Flutter.
}


class SoftphoneApp extends StatelessWidget {
  final SIPUAHelper helper = SIPUAHelper(); //  Instance pour gérer les connexions SIP.

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Softphone SIP',                             // Titre de l’application.
      theme: ThemeData(primarySwatch: Colors.teal),       //  Thème principal.
      home: LoginScreen(helper: helper),                  //  Écran de connexion SIP au démarrage.
      debugShowCheckedModeBanner: false,                  //  Masque le bandeau "debug".
    );
  }
}


class LoginScreen extends StatefulWidget {
  final SIPUAHelper helper;
  const LoginScreen({Key? key, required this.helper}) : super(key: key); // Injecte l'helper SIP.

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> implements SipUaHelperListener {
  // 📝 Contrôleurs pour les champs de texte
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _serverController = TextEditingController();

  final FocusNode _usernameFocusNode = FocusNode(); // Pour donner le focus auto au champ utilisateur.

  RegistrationState? _registerState; //  État de l'enregistrement SIP.
  Call? _activeCall;                 //  Appel actif (si en cours).
  bool _isConnecting = false;       //  Pour bloquer le bouton lors de la connexion.
  var uuid = Uuid();                //  Génère des UUID pour SIP.


  @override
  void initState() {
    super.initState();
    widget.helper.addSipUaHelperListener(this); //  Écoute les événements SIP.

    //  Donne automatiquement le focus au champ utilisateur après le rendu.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_usernameFocusNode);
    });
  }


  @override
  void dispose() {
    _usernameFocusNode.dispose();      // Libère le focus.
    _usernameController.dispose();     // Libère le contrôleur utilisateur.
    _passwordController.dispose();     // Libère le contrôleur mot de passe.
    _serverController.dispose();       // Libère le contrôleur serveur.
    super.dispose();
  }


  Future<void> _connectSIP() async {
    final username = _usernameController.text.trim(); //  Nom d’utilisateur.
    final password = _passwordController.text.trim(); //  Mot de passe.
    final server = _serverController.text.trim();     //  Adresse du serveur.

    // ✅ Vérifie que tous les champs sont remplis.
    if (username.isEmpty || password.isEmpty || server.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Veuillez remplir tous les champs requis.")),
      );
      return;
    }

    final settings = UaSettings(); // 🛠️ Crée les paramètres SIP.

    //  Accepte les certificats non valides (utile en dev).
    settings.webSocketSettings = WebSocketSettings();
    settings.webSocketSettings!.allowBadCertificate = true;

    //  Paramètres de base SIP
    settings.webSocketUrl = 'ws://$server:8089/asterisk/ws'; // WebSocket SIP
    settings.uri = 'sip:$username@$server';                  // URI SIP
    settings.authorizationUser = username;
    settings.password = password;
    settings.displayName = 'Flutter SIP UA';
    settings.userAgent = 'Flutter SIP UA';
    settings.host = server;
    settings.port = '5060'; // Port SIP par défaut
    settings.register = true;
    settings.transportType = TransportType.WS; // Type de transport : WebSocket

    // ️ Autres paramètres
    settings.sip_message_delay = 1000;
    settings.realm = 'asterisk';
    settings.register_expires = 3600; // 1h
    settings.sessionTimers = true;
    settings.iceGatheringTimeout = 30; // ICE timeout
    settings.instanceId = uuid.v4();   // 🔢 UUID unique
    settings.registrarServer = 'sip:$server';
    settings.connectionRecoveryMaxInterval = 60;
    settings.connectionRecoveryMinInterval = 10;
    settings.terminateOnMediaPortZero = true;

    //  Affiche un loader
    setState(() {
      _isConnecting = true;
    });

    //  Affichage debug
    print("WebSocket URL: ${settings.webSocketUrl}");
    print("URI: ${settings.uri}");
    print("Authorization User: ${settings.authorizationUser}");
    print("Host: ${settings.host}");
    print("Port: ${settings.port}");

    // ️ Démarre la connexion SIP
    try {
      await widget.helper.start(settings);               //  Initialise la connexion SIP.
      await Future.delayed(Duration(seconds: 3));        //  Attend la réponse du serveur.
    } catch (e, stacktrace) {
      print("Erreur lors du démarrage de SIPUAHelper : $e");
      print("Trace de l'erreur : $stacktrace");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur lors du démarrage de SIPUAHelper")),
      );
    }
  }






  @override
  Widget build(BuildContext context) {
    final state = _registerState?.state ?? RegistrationStateEnum.NONE; // 🟡 État par défaut

    return Scaffold(
      appBar: AppBar(title: Text('Connexion SIP')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Champs de saisie utilisateur / mot de passe / serveur
            TextField(controller: _usernameController, decoration: InputDecoration(labelText: 'Nom d’utilisateur')),
            TextField(controller: _passwordController, decoration: InputDecoration(labelText: 'Mot de passe'), obscureText: true),
            TextField(controller: _serverController, decoration: InputDecoration(labelText: 'Serveur SIP (ex: sip.mondomaine.com)')),
            SizedBox(height: 20),

            //  Bouton de connexion
            ElevatedButton(
              onPressed: _isConnecting ? null : _connectSIP,
              child: _isConnecting ? CircularProgressIndicator() : Text('Connexion SIP'),
            ),

            SizedBox(height: 20),

            //  Affiche l’état d’enregistrement
            Text('État SIP : ${state.toString().split('.').last}'),

            //  Si enregistré, propose d’aller au dialer
            if (state == RegistrationStateEnum.REGISTERED)
              ElevatedButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DialerScreen(helper: widget.helper, domain: _serverController.text, registerState: _registerState),
                    ),
                  );
                },
                child: Text('Aller au Dialer'),
              )
          ],
        ),
      ),
    );
  }


  @override
  registrationStateChanged(RegistrationState state) {
    setState(() {
      _registerState = state;

      //  Va au Dialer si l’enregistrement est réussi
      if (state.state == RegistrationStateEnum.REGISTERED && _isConnecting) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DialerScreen(helper: widget.helper, domain: _serverController.text),
          ),
        );
      }
    });
  }

  @override
  void callStateChanged(Call call, CallState state) {} //  Callback d’état d’appel

  @override
  void transportStateChanged(TransportState state) {}  //  Changement du transport

  @override
  void newMessage(SIPMessageRequest msg) {}            //  Nouveau message

  @override
  void onNewCall(Call call) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(' Appel entrant'),
        content: Text('Voulez-vous répondre à l’appel ?'),
        actions: [
          TextButton(
            onPressed: () {
              call.hangup(); // Rejeter l'appel
              Navigator.pop(context);
            },
            child: Text('Rejeter'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              call.answer({
                'mediaConstraints': {'audio': true, 'video': false}
              }); // Répondre avec audio uniquement
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CallScreen(call: call),
                ),
              );
            },
            child: Text('Répondre'),
          ),
        ],
      ),
    );
  }



  @override
  void onNewMessage(SIPMessageRequest msg) {}          // Message reçu

  @override
  void onNewNotify(Notify ntf) {}                      //  Notification SIP

  @override
  void onNewReinvite(ReInvite event) {}                //  Réinvitation SIP (ex: hold/resume)
}


// Déclaration d'un widget avec état pour l'écran de numérotation
class DialerScreen extends StatefulWidget {
  final SIPUAHelper helper; // Objet d'aide pour interagir avec SIP UA
  final String domain; // Domaine SIP pour composer les URI
  final RegistrationState? registerState; // État d'enregistrement SIP (optionnel)

  // Constructeur avec paramètres requis
  DialerScreen({required this.helper, required this.domain, this.registerState});

  @override
  _DialerScreenState createState() => _DialerScreenState(); // Création de l'état
}

// Classe d'état associée à DialerScreen
class _DialerScreenState extends State<DialerScreen> {
  String _typedNumber = ""; // Numéro que l'utilisateur a saisi

  @override
  Widget build(BuildContext context) {
    final state = widget.registerState?.state ?? RegistrationStateEnum.NONE; // Récupère l'état SIP, par défaut NONE

    return Scaffold(
      appBar: AppBar(title: Text("Clavier de numérotation")), // Barre d'app avec titre
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center, // Centrage vertical
        children: [
          Text(
            _typedNumber, // Affiche le numéro saisi
            style: TextStyle(fontSize: 32, letterSpacing: 2),
          ),
          SizedBox(height: 20), // Espacement
          Wrap(
            spacing: 20,
            runSpacing: 20,
            alignment: WrapAlignment.center, // Alignement centré horizontalement
            children: [
              // Boucle pour générer les boutons du clavier
              for (var digit in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'])
                _buildDialButton(digit),
            ],
          ),
          SizedBox(height: 20),
          Text('État SIP : ${state.toString().split('.').last}'), // Affiche l'état SIP sous forme de texte lisible
          SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center, // Centrage horizontal
            children: [
              IconButton(
                icon: Icon(Icons.backspace, size: 32), // Bouton pour supprimer un chiffre
                onPressed: _deleteDigit,
              ),
              SizedBox(width: 40), // Espacement horizontal
              ElevatedButton.icon(
                onPressed: _call, // Lance l'appel
                icon: Icon(Icons.phone, size: 32),
                label: Text('Appeler'),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                  backgroundColor: Colors.green, // Couleur du bouton
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Crée un bouton circulaire pour un chiffre
  Widget _buildDialButton(String label) {
    return ElevatedButton(
      onPressed: () => _addDigit(label), // Ajoute le chiffre au numéro
      style: ElevatedButton.styleFrom(
        shape: CircleBorder(),
        padding: EdgeInsets.all(20),
      ),
      child: Text(label, style: TextStyle(fontSize: 24)), // Affiche le chiffre
    );
  }

  // Ajoute un chiffre au numéro
  void _addDigit(String digit) {
    setState(() {
      _typedNumber += digit;
    });
  }

  // Supprime le dernier chiffre saisi
  void _deleteDigit() {
    setState(() {
      if (_typedNumber.isNotEmpty) {
        _typedNumber = _typedNumber.substring(0, _typedNumber.length - 1);
      }
    });
  }

  // Fonction pour lancer un appel SIP
  void _call() async {
    if (_typedNumber.isNotEmpty) {
      final uri = 'sip:$_typedNumber@${widget.domain}'; // Formate l’URI SIP
      try {
        final success = await widget.helper.call(uri); // Tente de lancer l'appel
        if (!success) {
          print("L'appel a échoué.");
        }
      } catch (e) {
        print("Erreur lors de l'appel: $e"); // Affiche une erreur si l'appel échoue
      }
    }
  }
}



// Écran affiché pendant un appel actif
class CallScreen extends StatefulWidget {
  final Call call; // Objet appel SIP
  CallScreen({required this.call}); // Constructeur

  @override
  _CallScreenState createState() => _CallScreenState(); // Crée l'état associé
}

// Classe d'état pour gérer l'appel en cours
class _CallScreenState extends State<CallScreen> {
  bool muted = false; // État du micro
  bool speakerOn = false; // État du haut-parleur
  Duration callDuration = Duration.zero; // Durée de l’appel
  late Timer _timer; // Timer pour suivre la durée

  @override
  void initState() {
    super.initState();
    _startCallTimer(); // Démarre le timer dès l'affichage de l'écran
  }

  // Démarre un timer qui met à jour la durée chaque seconde
  void _startCallTimer() {
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      setState(() {
        callDuration += Duration(seconds: 1);
      });
    });
  }

  // Active ou désactive le micro
  void _toggleMute() {
    setState(() {
      muted = !muted;
      if (muted) {
        widget.call.mute(); // Couper le micro
      } else {
        widget.call.unmute(); // Réactiver le micro
      }
    });
  }

  // Simule l'activation du haut-parleur
  void _toggleSpeaker() {
    setState(() {
      speakerOn = !speakerOn;
      print("Le haut-parleur doit être géré par un plugin externe.");
    });
  }

  // Termine l'appel et retourne à l’écran précédent
  void _hangUp() {
    widget.call.hangup(); // Envoie la commande de raccrocher
    _timer.cancel(); // Arrête le timer
    Navigator.pop(context); // Ferme l'écran
  }

  @override
  void dispose() {
    _timer.cancel(); // Nettoyage du timer
    super.dispose();
  }

  // Formate la durée au format MM:SS
  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    String callerInfo = widget.call.remote_display_name ?? 'Inconnu'; // Récupère le nom de l'appelant
    print("Appel entrant de : $callerInfo"); // Affiche dans la console

    return Scaffold(
      appBar: AppBar(title: Text('Appel en cours')), // Barre d'app avec titre
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center, // Centrage vertical
        children: [
          Icon(Icons.phone_in_talk, size: 100, color: Colors.green), // Icône de téléphone
          SizedBox(height: 20),
          Text(callerInfo, style: TextStyle(fontSize: 24)), // Nom ou identifiant de l'appelant
          SizedBox(height: 10),
          Text(_formatDuration(callDuration), style: TextStyle(fontSize: 20)), // Durée de l’appel
          SizedBox(height: 40),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly, // Espacement équitable des boutons
            children: [
              IconButton(
                icon: Icon(muted ? Icons.mic_off : Icons.mic, size: 36), // Icône micro ON/OFF
                onPressed: _toggleMute, // Bouton pour activer/désactiver le micro
              ),
              IconButton(
                icon: Icon(Icons.call_end, color: Colors.red, size: 48), // Bouton raccrocher
                onPressed: _hangUp,
              ),
              IconButton(
                icon: Icon(speakerOn ? Icons.volume_up : Icons.hearing, size: 36), // Icône haut-parleur ON/OFF
                onPressed: _toggleSpeaker,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

