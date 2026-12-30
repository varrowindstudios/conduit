import Foundation

extension CDTHost {
    /// Tailscale sets this header itself and removes any copy a visitor sends.
    private static let loginHeader = "Tailscale-User-Login"

    func response(to request: CDTHTTPRequest) -> CDTHTTPResponse {
        guard let identity, request.header(Self.loginHeader) == identity.login else { return .empty(.forbidden) }
        let visitor = CDTVisitor(request)
        noteVisit(from: visitor)
        switch (request.method, request.path.first, request.path.count) {
        case (.get, CDTPath.projects, 1):
            // Leaves out what the device could never install.
            return json(projects.filter { $0.target(for: visitor.platform) != nil }.map { describe($0, for: visitor) })
        case (.get, CDTPath.networks, 1):
            return json(CDTNetworks.current())
        case (.get, CDTPath.projects, 4) where request.path[2] == CDTPath.crashes:
            return crash(request.path[3], project: request.path[1])
        case (.post, CDTPath.reports, 2):
            guard request.header(CDTAddress.requestHeader) != nil else { return .empty(.forbidden) }
            return keepReport(request.body, name: request.path[1])
        case (.post, CDTPath.projects, 3):
            guard request.header(CDTAddress.requestHeader) != nil else { return .empty(.forbidden) }
            return change(project: request.path[1], action: request.path[2], visitor: visitor, body: request.body)
        case (.get, CDTPath.builds, 4), (.head, CDTPath.builds, 4):
            guard let device = UUID(uuidString: request.path[2]) else { return .empty(.notFound) }
            return download(build: request.path[1], device: device, file: request.path[3], address: identity.address)
        default:
            return .empty(.notFound)
        }
    }

    private func keepReport(_ data: Data, name: String) -> CDTHTTPResponse {
        // The name becomes a file's name, so it can't hold a path or be hidden.
        guard let name = name.removingPercentEncoding, !name.hasPrefix("."), !name.contains("/"),
              !name.contains("\0"), name.hasSuffix(".\(CDTCrashReport.fileExtension)")
        else { return .empty(.unknownApp) }
        return receiveReport(data, name: name) ? .empty(.ok) : .empty(.unknownApp)
    }

    private func crash(_ id: String, project: String) -> CDTHTTPResponse {
        // Only names from the list are looked up, never a path that a visitor made up.
        guard let project = UUID(uuidString: project), let name = id.removingPercentEncoding,
              let file = CDTStorage.crashReports(for: project).first(where: {
                  $0.deletingPathExtension().lastPathComponent == name
              }),
              let text = try? CDTCrashReport(file: file)?.text()
        else { return .empty(.notFound) }
        return .text(text)
    }

    private func change(project: String, action: String, visitor: CDTVisitor, body: Data) -> CDTHTTPResponse {
        guard let id = UUID(uuidString: project), projects.contains(where: { $0.id == id }) else {
            return .empty(.notFound)
        }
        switch action {
        case CDTPath.build: build(id, for: visitor)
        case CDTPath.stop: stop(id)
        case CDTPath.upload:
            guard let platforms = try? JSONDecoder().decode([CDTPlatform].self, from: body) else {
                return .empty(.badRequest)
            }
            upload(id, for: platforms)
        default: return .empty(.notFound)
        }
        guard let project = projects.first(where: { $0.id == id }) else { return .empty(.notFound) }
        return json(describe(project, for: visitor))
    }

    private func download(build: String, device: UUID, file: String, address: CDTAddress) -> CDTHTTPResponse {
        guard let project = projects.first(where: { $0.builds.contains { $0.id.uuidString == build } }),
              let build = project.builds.first(where: { $0.id.uuidString == build })
        else { return .empty(.notFound) }
        switch file {
        case CDTPath.app:
            return .file(CDTStorage.app(for: build.id)) { [weak self] in
                await self?.recordDownload(of: build.id, from: project.id, by: device)
            }
        case CDTPath.manifest:
            let manifest = CDTManifest(build: build, device: device, address: address)
            guard let data = try? manifest.data() else { return .empty(.notFound) }
            return .propertyList(data)
        default:
            return .empty(.notFound)
        }
    }

    private func json(_ value: some Encodable) -> CDTHTTPResponse {
        guard let data = try? JSONEncoder().encode(value) else { return .empty(.notFound) }
        return .json(data)
    }
}
