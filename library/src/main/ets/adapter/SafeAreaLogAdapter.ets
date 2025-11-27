import { hilog } from "@kit.PerformanceAnalysisKit"
import { BusinessError } from "@kit.BasicServicesKit"

export interface SafeAreaLogAdapter {
  log(level: number, message: string): void
}

export class SafeAreaLogger {
  public static adapter: SafeAreaLogAdapter | undefined

  public static debug(message: string) {
    SafeAreaLogger.adapter?.log(hilog.LogLevel.DEBUG, message)
  }

  public static info(message: string) {
    SafeAreaLogger.adapter?.log(hilog.LogLevel.INFO, message)
  }

  public static warn(message: string) {
    SafeAreaLogger.adapter?.log(hilog.LogLevel.WARN, message)
  }

  public static error(message: string) {
    SafeAreaLogger.adapter?.log(hilog.LogLevel.ERROR, message)
  }

  public static businessError(message: string, error: BusinessError) {
    const businessErrorMsg = `BusinessError: [code: ${error.code}, name: ${error.name}, message: ${error.message}]`
    SafeAreaLogger.adapter?.log(hilog.LogLevel.ERROR, message + businessErrorMsg)
  }
}