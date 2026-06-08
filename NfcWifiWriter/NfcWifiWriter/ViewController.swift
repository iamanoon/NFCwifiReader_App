//
//  ViewController.swift
//  NfcWifiWriter
//
//  Created by Jean-Guy Lafleur on 2026-06-05.
//
import UIKit
import CoreNFC

class ViewController: UIViewController, NFCNDEFReaderSessionDelegate {

    // Properties to hold our NFC session and the Wi-Fi data string
    var nfcSession: NFCNDEFReaderSession?
    var wifiPayloadString = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Setup a simple button in the center of the screen
        let writeButton = UIButton(type: .system)
        writeButton.setTitle("Write Wi-Fi to Tag", for: .normal)
        writeButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 20)
        writeButton.addTarget(self, action: #selector(didTapWrite), for: .touchUpInside)
        
        writeButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(writeButton)
        NSLayoutConstraint.activate([
            writeButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            writeButton.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    @objc func didTapWrite() {
        // 1. Define your Wi-Fi credentials using the official standard format:
        // WIFI:S:<SSID>;T:<WPA|WEP|blank>;P:<PASSWORD>;;
        let ssid = "Your_Network_Name"
        let password = "Your_Password"
        let encryption = "WPA"
        
        wifiPayloadString = "WIFI:S:\(ssid);T:\(encryption);P:\(password);;"

        // 2. Check if the iPhone supports NFC reading/writing
        guard NFCNDEFReaderSession.readingAvailable else {
            let alert = UIAlertController(title: "Not Supported", message: "This device does not support NFC tag writing.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }

        // 3. Start the NFC Session
        nfcSession = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
        nfcSession?.alertMessage = "Hold your iPhone near a blank or rewritable NFC tag."
        nfcSession?.begin()
    }

    // MARK: - NFCNDEFReaderSessionDelegate

    // This delegate method triggers when a physical NFC tag is detected near the phone
    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        guard tags.count == 1 else {
            session.invalidate(errorMessage: "More than one tag detected. Please try again with only one tag.")
            return
        }
        
        let tag = tags.first!
        
        // Connect to the physical tag
        session.connect(to: tag) { (error: Error?) in
            if let error = error {
                session.invalidate(errorMessage: "Connection failed: \(error.localizedDescription)")
                return
            }
            
            // Query the tag to make sure it's writable
            tag.queryNDEFStatus { (status: NFCNDEFStatus, capacity: Int, error: Error?) in
                guard error == nil else {
                    session.invalidate(errorMessage: "Failed to query tag status.")
                    return
                }
                
                if status == .readOnly {
                    session.invalidate(errorMessage: "This tag is locked/read-only.")
                    return
                } else if status == .readWrite {
                    
                    // Create the NDEF Text Record containing our Wi-Fi string
                    // \u{02} tells the tag the text encoding is UTF-8
                    let textPayload = Data("\u{02}en\(self.wifiPayloadString)".utf8)
                    
                    let record = NFCNDEFPayload(
                        format: .nfcWellKnown,
                        type: Data("T".utf8), // "T" specifies a Text record
                        identifier: Data(),
                        payload: textPayload
                    )
                    
                    let message = NFCNDEFMessage(records: [record])
                    
                    // Write the message to the tag
                    tag.writeNDEF(message) { (error: Error?) in
                        if let error = error {
                            session.invalidate(errorMessage: "Write failed: \(error.localizedDescription)")
                        } else {
                            session.alertMessage = "Wi-Fi credentials written successfully!"
                            session.invalidate()
                        }
                    }
                } else {
                    session.invalidate(errorMessage: "Unknown/Unsupported tag type.")
                }
            }
        }
    }

    // Triggers if there's an error starting the session, or if the user clicks "Cancel"
    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        print("Session closed: \(error.localizedDescription)")
    }
    
    // Required template method by Apple, even if you are only writing data.
    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {}
}
