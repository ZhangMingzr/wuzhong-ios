import SwiftUI
import UIKit

// 水墨深色 + 描金配色，和安卓/PC 版主视觉一致：墨底、宣纸、朱红、青蓝。
enum Ink {
    static let bg = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let bg2 = Color(red: 0.11, green: 0.11, blue: 0.12)
    static let paper = Color(red: 0.92, green: 0.90, blue: 0.85)
    static let gold = Color(red: 0.83, green: 0.70, blue: 0.42)
    static let red = Color(red: 0.72, green: 0.20, blue: 0.18)
    static let blue = Color(red: 0.35, green: 0.55, blue: 0.72)
    static let green = Color(red: 0.36, green: 0.60, blue: 0.45)
    static let dim = Color(red: 0.55, green: 0.55, blue: 0.58)
}

struct InkButtonStyle: ButtonStyle {
    var filled: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(filled ? Ink.bg : Ink.paper)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(filled ? Ink.gold : Color.white.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(filled ? Color.clear : Ink.gold.opacity(0.45), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

// 星级：实心星，最多 5
struct StarsView: View {
    var count: Int
    var size: CGFloat = 9

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<max(count, 1), id: \.self) { _ in
                Image(systemName: "star.fill")
                    .font(.system(size: size))
                    .foregroundColor(Ink.gold)
            }
        }
    }
}

// 一张牌面小图 + 名字 + 星
struct CardTile: View {
    var card: Card
    var width: CGFloat

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Ink.bg2)
                image
                    .resizable()
                    .scaledToFit()
                    .cornerRadius(8)
            }
            .frame(width: width, height: width * 1.5)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Ink.gold.opacity(0.35), lineWidth: 1)
            )

            Text(card.name)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Ink.paper)
                .lineLimit(1)
                .frame(width: width)
            StarsView(count: card.starCount, size: 7)
        }
    }

    private var image: Image {
        let name = CardDB.assetName(card.id)
        if let ui = UIImage(named: name) {
            return Image(uiImage: ui)
        }
        return Image(systemName: "square.dashed")
    }
}

struct KindBadge: View {
    var text: String
    var color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(color.opacity(0.16))
            )
    }
}
