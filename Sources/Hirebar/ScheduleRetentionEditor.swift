import HirebarApplication
import SwiftUI

struct ScheduleRetentionEditor: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Form {
            if model.schedule != nil {
                Section {
                    hourStepper("Postula-tú", \.horaPostulaTu)
                    hourStepper("Resumen diario", \.horaResumenDiario)
                    hourStepper("Modo sombra", \.horaSombra)
                    hourStepper("Limpieza de domingo", \.horaLimpiezaDomingo)
                    hourStepper("Carrusel: silencio desde", \.carruselSilencioDesde)
                    hourStepper("Carrusel: silencio hasta", \.carruselSilencioHasta)
                    hourStepper("Carrusel: hora alterna", \.carruselHoraAlterna)
                } header: {
                    Text("Horarios")
                } footer: {
                    Text("Hora del día (0 a 23) en que el programador interno hace cada cosa.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if model.retention != nil {
                Section {
                    dayStepper("Ejecuciones", \.ejecucionesDias)
                    dayStepper("Listas", \.listasDias)
                    dayStepper("Turnos", \.turnosDias)
                    dayStepper("Seguimientos terminados", \.seguimientosTerminadosDias)
                    dayStepper("Eventos", \.eventosDias)
                    dayStepper("Informes", \.informesDias)
                    dayStepper("Grabaciones", \.grabacionesDias)
                    dayStepper("Videos", \.videosDias)
                    dayStepper("Descartados", \.descartadosDias)
                    Stepper(value: model.retentionBinding(\.metricasSemanas), in: 1...104) {
                        LabeledContent("Métricas (semanas)", value: "\(model.retention?.metricasSemanas ?? 0)")
                    }
                } header: {
                    Text("Retención de datos")
                } footer: {
                    Text("Cuántos días (o semanas) se guarda cada tipo de dato antes de borrarse solo.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func hourStepper(_ title: String, _ keyPath: WritableKeyPath<EnginePolicy.Scheduler, Int>) -> some View {
        Stepper(value: model.scheduleBinding(keyPath), in: 0...23) {
            LabeledContent(title, value: "\(model.schedule?[keyPath: keyPath] ?? 0):00")
        }
    }

    private func dayStepper(_ title: String, _ keyPath: WritableKeyPath<RetentionPolicy, Int>) -> some View {
        Stepper(value: model.retentionBinding(keyPath), in: 1...3650) {
            LabeledContent(title, value: "\(model.retention?[keyPath: keyPath] ?? 0)")
        }
    }
}
