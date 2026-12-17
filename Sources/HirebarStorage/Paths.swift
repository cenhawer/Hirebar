import CryptoKit
import Foundation
import HirebarApplication
import HirebarDomain

extension Paths {
    public static func ensure() {
        for dir in [root, workspace, runs, reports, prospecting, linkedIn, content, state, backups, logs] {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    static let previousVersions: [String: Set<String>] = [
        "instrucciones-contenido-publicar.md": [
            "8f041bf1473a1dede8149c39eefe174b14d2927c3794aced00b781f320dca603",
            "aa827aa80f45c48e537eacf1905fb99f7b864466f3222c4a0ee384988e956201",
            "33394746cd677551883cec6a81388189771995e84705cca957bedc9fb6046d38",
            "c84254fb1ade7117e9289e504c73a1851d07b9912eaf9c6aca9eb170c6b8ae5d",
            "d83f1e8d47fbe59cb06c9e46ffd55282531b6d37b91fbd824159b2a381d63de5",
            "ae157e9663adc871fa26b00ac26c288e1bef5179337958a8f040f9bc0220bae1",
        ],
        "instrucciones-contenido.md": [
            "927f6b8cdc372a904aedd28620f9f149f654e9a33539e9ea4c3f81ecffafd8e6",
            "1618456f47c450daf4142541104ae2ec9087dbb78875d2d2088e47c4ad008356",
            "814c1ce046b4f1d0b1c3f53bbd8683bc62ae0ec73340232c4fc0ad6c632ffb18",
            "7d0570183da32781761a75b9ababc55aeaa9984431225a254c776db5ee110bc5",
            "8e4506f6384978408a6401c874ef9f7d6c4c254db55e0bac75cbeeb146b2f1c6",
            "32e5749cf889a58515410d93904e90464474944056d3695cba4f66f88a6c8af2",
            "fe003991a2ae9ea1b25b737cde0fc1a6e1e75bb8213caf2c96f22b4b2ed3e292",
            "db7fa978455f0893a60c0399bc60419a2612fb446b3f73f822a52250afebcb93",
            "e20353453c4f9dea20b3925709b6c762aeddc2c0dfab9c036970ea3f7efec51f",
            "9dcc00aa0e7d6aa9e2fe0fb952dc45291f32fcf4bcb918d45f1c80df702e1430",
            "d15f30cfdb755fd5eb9cc1b9f7329b07c7b0ea057423776c14e66871e5ecb73b",
            "21d16535d54d68e22933b140452c80eaaa0a41cd273f7ea483e143ccebd400fe",
        ],
        "instrucciones-empleo.md": [
            "9a5f8307fbae0f8eaf39efdd29a9b0baa6d8cfa91e3f21e0b6baed7bd131df76",
            "27cf902a05be75b37dbf8ee0c43ab9f60d45e35372bea1b4551bece7de4b4bdc",
            "7f0644bbb999f31aaa95f16d596eb1a573e7f308a8dd9c70ad769e2b6abad257",
        ],
        "instrucciones-freelance.md": [
            "87e9d3076ff683fc6a318e4029973eb8facf9193e9b3f98453b227d613fd7ed4",
            "43116443f637c116476d90d6418bf920e58d0b7e0f1dffb60da8e5c47c32a573",
            "66ecc485bc2d6cf666e04344b3a6c445d7d0dc981ec67e7cd6bb1fc9916d4f18",
            "91712e3ceda29d71764eba74c5fa8b43851f9c02a76e61d97128a082a384f2ca",
        ],
        "instrucciones-portales-empleo.md": [
            "5a6848c1e8abe89bbba134e88702b3408f8ac617c0dda5adcf28335c9ee795ee",
            "81a8d54bdb838f1064e2159a0f5f06ab5191f190d05916934ec13d28aa4fccb8",
        ],
        "instrucciones-portales-freelance.md": [
            "ec168296d7802c7ddc4b69a56af3694e3169b11409c5537e193c53b641a67e9e",
            "c89878bab55da37de6702129746e0689261496417cfb254c9b16466e6b8ca602",
        ],
        "instrucciones-prospeccion-envio.md": ["2ca940762ff9cca8f53b38c0790c77344d0dfdf1ba17ff1828810d809bbd72b2"],
        "instrucciones-prospeccion.md": [
            "a6c6ad9fcb07e3a7827594e1e75b75edecd750466e952323a299619fed7be8a2",
            "fccf9290a49de2dbc110609493713e01b8caae38e1b7b48a0863c5917b800a26",
            "4127ed9bcab55eec99e0df00aec35f912ba8e8b6173f9a3f6d37c218bb95abb5",
            "5131f4fad284b221eb3ed6e04be03d583c0584b46eefa15f7ef6e99b0155f0ed",
        ],
        "instrucciones-redes.md": ["11ca75e85c7dd4ef18905b1cf168ff7687e470d4e3eb72c479cabbbd223a6990"],
        "instrucciones-semanal.md": ["512fc66c8cb749777d8ff5a1116273d64d4b57a4ee122b169612091427364e03"],
        "instrucciones-seguimiento.md": [
            "7da33ef4ef15fed7ee3013544cf47503c4844f95f98be857cfded350931e4b4a",
            "9a5dc251512b4b013106efa329352c2e53e40b6e11b0896c087a352c7112d231",
            "16f1bee44aa871b0cfbda6d5bc9a6937bf5c4431fa3f8ac4a45a1258088bf445",
        ],
        "instrucciones-seguimiento-envio.md": [
            "e64b7d3f3242749faff356463741cf88ac68ebcfc8bbf8204e2718790e52fab7",
            "ce5c95c927cb0572f3f3681bcb7b67f2f03821de76c23763487775a73650e11d",
        ],
        "instrucciones-linkedin-publicar.md": ["b6604d2d7866712fa468e70de3d81595d8672a14a078a9753e171061d2d73a44"],
    ]

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public static func installTemplates(from bundled: URL?) {
        guard let bundled else { return }
        ensure()
        let fm = FileManager.default
        let pairs: [(String, URL)] = [
            ("inicial", workspace),
        ]
        for (folder, target) in pairs {
            let source = bundled.appendingPathComponent(folder)
            guard let files = try? fm.contentsOfDirectory(atPath: source.path) else { continue }
            for name in files where !name.hasPrefix(".") {
                let destination = target.appendingPathComponent(name)
                let original = source.appendingPathComponent(name)
                if !fm.fileExists(atPath: destination.path) {
                    try? fm.copyItem(at: original, to: destination)
                } else if let installed = try? Data(contentsOf: destination),
                          let fresh = try? Data(contentsOf: original), installed != fresh,
                          previousVersions[name]?.contains(sha256(installed)) == true {
                    try? fresh.write(to: destination, options: .atomic)
                }
            }
        }
    }
}
