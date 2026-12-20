import SwiftUI
import UIKit

struct GalleryView: View {
    @State private var keyword: String = ""
    @State private var filter: String = "全部"
    @State private var sort: String = "默认"

    private let filters = ["全部", "攻击", "防御", "控制", "装备", "功能", "大秦", "三国", "红星"]
    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 12)]

    private var list: [Card] {
        var arr = CardDB.pool
        switch filter {
        case "攻击": arr = arr.filter { $0.mainKind == "attack" }
        case "防御": arr = arr.filter { $0.mainKind == "def" }
        case "控制": arr = arr.filter { $0.mainKind == "control" }
        case "装备": arr = arr.filter { $0.mainKind == "equip" }
        case "功能": arr = arr.filter { $0.mainKind == "func" }
        case "大秦": arr = arr.filter { $0.qinOnly == true }
        case "三国": arr = arr.filter { $0.sgOnly == true }
        case "红星": arr = arr.filter { $0.redStar == true }
        default: break
        }
        let k = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if !k.isEmpty {
            arr = arr.filter { $0.searchKey.contains(k.lowercased()) }
        }
        switch sort {
        case "星级↓": arr.sort { $0.starCount > $1.starCount }
        case "星级↑": arr.sort { $0.starCount < $1.starCount }
        case "名字": arr.sort { $0.name < $1.name }
        default: break
        }
        return arr
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                searchBar
                chips
                Text("共 \(list.count) 张")
                    .font(.system(size: 12))
                    .foregroundColor(Ink.dim)

                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(list) { card in
                        NavigationLink(destination: CardDetailView(card: card)) {
                            CardTile(card: card, width: 92)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .padding(14)
        }
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle("卡牌图鉴")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Ink.dim)
            TextField("", text: $keyword)
                .placeholder(when: keyword.isEmpty) {
                    Text("搜索牌名或编号").foregroundColor(Ink.dim)
                }
                .foregroundColor(Ink.paper)
                .autocapitalization(.none)
                .disableAutocorrection(true)
            if !keyword.isEmpty {
                Button(action: { keyword = "" }) {
                    Image(systemName: "xmark.circle.fill").foregroundColor(Ink.dim)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Ink.bg2))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Ink.gold.opacity(0.25), lineWidth: 1))
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["默认", "星级↓", "星级↑", "名字"], id: \.self) { o in
                    Button(action: { sort = o }) {
                        Text("排序 " + o)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(sort == o ? Ink.bg : Ink.paper.opacity(0.8))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(sort == o ? Ink.green : Color.white.opacity(0.07)))
                    }
                }
                Divider().frame(height: 18).background(Color.white.opacity(0.15))
                ForEach(filters, id: \.self) { f in
                    Button(action: { filter = f }) {
                        Text(f)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(filter == f ? Ink.bg : Ink.paper)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(filter == f ? Ink.gold : Color.white.opacity(0.07))
                            )
                    }
                }
            }
        }
    }
}

struct CardDetailView: View {
    var card: Card

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                imageBlock
                header
                if !card.tags.isEmpty {
                    tagRow
                }
                Divider().background(Ink.gold.opacity(0.2))
                skillBlock
                Text("编号 " + card.id)
                    .font(.system(size: 11))
                    .foregroundColor(Ink.dim)
            }
            .padding(16)
        }
        .background(Ink.bg.ignoresSafeArea())
        .navigationTitle(card.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var imageBlock: some View {
        HStack {
            Spacer()
            content
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 320)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Ink.gold.opacity(0.4), lineWidth: 1))
            Spacer()
        }
    }

    private var content: Image {
        let name = CardDB.assetName(card.id)
        if let ui = Art.ui(name) { return Image(uiImage: ui) }
        return Image(systemName: "square.dashed")
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(card.name)
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(Ink.paper)
            StarsView(count: card.starCount, size: 14)
            Spacer()
            KindBadge(text: card.mainKindName, color: color(for: card.mainKind))
        }
    }

    private var tagRow: some View {
        HStack(spacing: 6) {
            ForEach(card.tags, id: \.self) { t in
                Text(t)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Ink.red)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Ink.red.opacity(0.15)))
            }
            Spacer()
        }
    }

    private var skillBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            if card.skillList.isEmpty {
                Text("这张牌暂无技能文案").foregroundColor(Ink.dim)
            }
            ForEach(card.skillList) { s in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        KindBadge(text: s.kindName, color: color(for: s.kind))
                        if let el = s.elementName {
                            KindBadge(text: el, color: el == "物理" ? Ink.blue : Ink.green)
                        }
                        if let v = s.val, v > 0 {
                            Text("数值 \(v)")
                                .font(.system(size: 11))
                                .foregroundColor(Ink.dim)
                        }
                        Spacer()
                    }
                    Text(s.describe)
                        .font(.system(size: 14))
                        .foregroundColor(Ink.paper.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Ink.bg2))
            }
        }
    }

    private func color(for kind: String) -> Color {
        switch kind {
        case "attack": return Ink.red
        case "def": return Ink.blue
        case "control": return Ink.green
        case "equip": return Ink.gold
        default: return Ink.dim
        }
    }
}

extension View {
    func placeholder<Content: View>(when shouldShow: Bool,
                                    alignment: Alignment = .leading,
                                    @ViewBuilder placeholder: () -> Content) -> some View {
        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}
