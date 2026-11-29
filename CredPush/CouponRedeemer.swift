import UIKit

/// 用券（发短信 → 填验证码 → 提交），走面板 /api/coupon/*。
/// 账号总览（根面板）和账号详情页共用同一套流程，行为保持一致。
enum CouponRedeemer {

    static func run(from vc: UIViewController, phone: String, no: String, name: String,
                    onDone: @escaping (Bool) -> Void) {
        guard !no.isEmpty else {
            alert(vc, "不能兑换", "这张券没有券号")
            onDone(false)
            return
        }
        let a = UIAlertController(
            title: name,
            message: "用掉这张券？\n会给 \(phone) 发一条短信验证码",
            preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in onDone(false) })
        a.addAction(UIAlertAction(title: "发送验证码", style: .default) { _ in
            send(vc: vc, phone: phone, no: no, name: name, onDone: onDone)
        })
        vc.present(a, animated: true)
    }

    private static func send(vc: UIViewController, phone: String, no: String, name: String,
                             onDone: @escaping (Bool) -> Void) {
        Net.callPanel("/api/coupon/send",
                      json: ["phone": phone, "pcard_no": no], timeout: 90) { r in
            switch r {
            case .failure(let e):
                alert(vc, "发送失败", e.localizedDescription)
                onDone(false)
            case .success(let obj):
                let d = obj as? [String: Any] ?? [:]
                if (d["ok"] as? Bool) == true {
                    askCode(vc: vc, phone: phone, no: no, name: name,
                            serial: (d["serial"] as? String) ?? "", onDone: onDone)
                } else {
                    alert(vc, "发送失败", (d["msg"] as? String) ?? "未知错误")
                    onDone(false)
                }
            }
        }
    }

    private static func askCode(vc: UIViewController, phone: String, no: String, name: String,
                                serial: String, onDone: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: "输入验证码", message: "\(name) · 短信已发到 \(phone)",
                                  preferredStyle: .alert)
        a.addTextField { tf in
            tf.placeholder = "短信验证码"
            tf.keyboardType = .numberPad
            tf.autocorrectionType = .no
        }
        a.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in onDone(false) })
        a.addAction(UIAlertAction(title: "提交", style: .default) { _ in
            let code = (a.textFields?.first?.text ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard code.count >= 4 else {
                alert(vc, "验证码不对", "至少要 4 位")
                onDone(false)
                return
            }
            submit(vc: vc, phone: phone, no: no, name: name, code: code,
                   serial: serial, onDone: onDone)
        })
        vc.present(a, animated: true)
    }

    private static func submit(vc: UIViewController, phone: String, no: String, name: String,
                               code: String, serial: String, onDone: @escaping (Bool) -> Void) {
        Net.callPanel("/api/coupon/use",
                      json: ["phone": phone, "pcard_no": no, "code": code, "serial": serial],
                      timeout: 150) { r in
            switch r {
            case .failure(let e):
                alert(vc, "兑换失败", e.localizedDescription)
                onDone(false)
            case .success(let obj):
                let d = obj as? [String: Any] ?? [:]
                if (d["ok"] as? Bool) == true {
                    // 本地立刻剔除这张券（总览卡片 / 详情页同步消失）
                    AccountCache.dropCoupon(phone: phone, no: no)
                    alert(vc, "✓ 兑换成功", "\(name) 已提交，24 小时内到账")
                    onDone(true)
                } else {
                    var m = (d["msg"] as? String) ?? "未知错误"
                    if let h = d["hint"] as? String, !h.isEmpty { m += "\n" + h }
                    alert(vc, "兑换失败", m)
                    onDone(false)
                }
            }
        }
    }

    private static func alert(_ vc: UIViewController, _ t: String, _ m: String) {
        let a = UIAlertController(title: t, message: m, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "好", style: .default))
        vc.present(a, animated: true)
    }
}
